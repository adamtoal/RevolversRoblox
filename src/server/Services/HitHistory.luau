--!strict
-- Rolling history of every character's hitboxes on the server, for checking a shot against where the
-- shooter saw the target. One snapshot per server frame (PostSimulation), kept for
-- Config/Combat.SnapshotHistory seconds. Times are Workspace:GetServerTimeNow().
-- Nothing is ever moved: lookups return plain boxes (Shared/HitBoxes).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared:WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript)
local HitBoxes = require(Shared:WaitForChild("HitBoxes") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)

-- Studio-only target dummies (HitDebugService) are tracked like players.
local DUMMY_TAG = "HitDebugDummy"

type Snapshot = { t: number, root: Vector3, cframes: { CFrame } }
type Track = { names: { string }, sizes: { Vector3 }, parts: { BasePart }, snaps: { Snapshot } }

local HitHistory = {}
HitHistory.DUMMY_TAG = DUMMY_TAG

local tracks: { [Model]: Track } = {}

local function newTrack(character: Model): Track?
	local parts = HitBoxes.parts(character)
	if #parts == 0 or character:FindFirstChild("HumanoidRootPart") == nil then return nil end
	local names, sizes = {}, {}
	for i, part in parts do
		names[i], sizes[i] = part.Name, part.Size
	end
	return { names = names, sizes = sizes, parts = parts, snaps = {} }
end

local function record(character: Model, now: number)
	local track = tracks[character]
	if track == nil then
		track = newTrack(character)
		if track == nil then return end
		tracks[character] = track
	end
	assert(track)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then return end
	local cframes = table.create(#track.parts)
	for i, part in track.parts do
		cframes[i] = part.CFrame
	end
	local snaps = track.snaps
	table.insert(snaps, { t = now, root = root.Position, cframes = cframes })
	while #snaps > 1 and snaps[1].t < now - Combat.SnapshotHistory do
		table.remove(snaps, 1)
	end
end

-- Characters that can be shot, right now.
function HitHistory.targets(): { Model }
	local list = {}
	for _, who in Participants.all() do
		local character = Participants.character(who)
		if character and character.Parent then
			table.insert(list, character)
		end
	end
	for _, dummy in CollectionService:GetTagged(DUMMY_TAG) do
		if dummy:IsA("Model") and dummy.Parent then
			table.insert(list, dummy)
		end
	end
	return list
end

local function boxesOf(track: Track, cframes: { CFrame }): { HitBoxes.Box }
	local boxes = table.create(#cframes)
	for i, cframe in cframes do
		boxes[i] = { name = track.names[i], cframe = cframe, size = track.sizes[i] }
	end
	return boxes
end

-- The character's hitboxes at server time `t`, blended between the two snapshots around it.
-- Outside the history it uses the nearest end. Across a respawn or teleport it uses the nearer
-- snapshot instead of blending. Second result: how far `t` was from the history (0 = inside).
function HitHistory.at(character: Model, t: number): ({ HitBoxes.Box }?, number)
	local track = tracks[character]
	if track == nil or #track.snaps == 0 then return nil, math.huge end
	local snaps = track.snaps
	if t <= snaps[1].t then
		return boxesOf(track, snaps[1].cframes), snaps[1].t - t
	end
	local last = snaps[#snaps]
	if t >= last.t then
		return boxesOf(track, last.cframes), t - last.t
	end
	for i = #snaps - 1, 1, -1 do
		local a = snaps[i]
		if a.t <= t then
			local b = snaps[i + 1]
			if (b.root - a.root).Magnitude > Combat.SnapshotTeleportDistance then
				local nearer = if t - a.t < b.t - t then a else b
				return boxesOf(track, nearer.cframes), 0
			end
			local alpha = (t - a.t) / (b.t - a.t)
			local cframes = table.create(#a.cframes)
			for j, cframe in a.cframes do
				cframes[j] = cframe:Lerp(b.cframes[j], alpha)
			end
			return boxesOf(track, cframes), 0
		end
	end
	return boxesOf(track, snaps[1].cframes), 0
end

-- Root position at time `t` (blended), for matching what a client drew.
function HitHistory.rootAt(character: Model, t: number): Vector3?
	local track = tracks[character]
	if track == nil or #track.snaps == 0 then return nil end
	local snaps = track.snaps
	if t <= snaps[1].t then return snaps[1].root end
	if t >= snaps[#snaps].t then return snaps[#snaps].root end
	for i = #snaps - 1, 1, -1 do
		local a = snaps[i]
		if a.t <= t then
			local b = snaps[i + 1]
			return a.root:Lerp(b.root, (t - a.t) / (b.t - a.t))
		end
	end
	return snaps[1].root
end

-- The server time in [from, to] at which the root was nearest `position`, and that distance.
-- Tells how far in the past a client was drawing this character.
function HitHistory.matchTime(character: Model, position: Vector3, from: number, to: number): (number?, number)
	local track = tracks[character]
	if track == nil then return nil, math.huge end
	local bestT, bestDistance = nil, math.huge
	local snaps = track.snaps
	for i = 1, #snaps - 1 do
		local a, b = snaps[i], snaps[i + 1]
		if b.t >= from and a.t <= to and (b.root - a.root).Magnitude <= Combat.SnapshotTeleportDistance then
			-- Nearest point on the segment a.root -> b.root.
			local ab = b.root - a.root
			local lengthSquared = ab:Dot(ab)
			local alpha = if lengthSquared > 1e-9 then math.clamp((position - a.root):Dot(ab) / lengthSquared, 0, 1) else 0
			local distance = (a.root + ab * alpha - position).Magnitude
			if distance < bestDistance then
				bestT, bestDistance = a.t + (b.t - a.t) * alpha, distance
			end
		end
	end
	return bestT, bestDistance
end

function HitHistory.start()
	RunService.PostSimulation:Connect(function()
		local now = Workspace:GetServerTimeNow()
		local alive: { [Model]: boolean } = {}
		for _, character in HitHistory.targets() do
			alive[character] = true
			record(character, now)
		end
		for character in tracks do
			if not alive[character] then
				tracks[character] = nil -- removed or replaced: a new character starts a new track
			end
		end
	end)
end

return HitHistory
