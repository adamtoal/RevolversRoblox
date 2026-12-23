--!strict
-- Developer-only hit registration diagnostics, server side (Config/HitDebug). Changes no outcome.
-- For every shot it joins what the shooter's client saw (sent by Client/Controllers/HitDebugController
-- on the HitDebugReport remote) with what the server decided (ShotService.resolveShot), then logs one
-- line and draws it in Workspace.HitDebug:
--   cyan = client aim ray, yellow = server ray, red = hitboxes now on the server,
--   green = hitboxes rewound to what the client saw, blue = hitboxes as the client drew them,
--   white ball = server impact, magenta ball = client's predicted impact, orange box = blocking wall.
-- Also turns the delay probe batches into "this client draws X this many ms in the past", and spawns
-- the Studio target dummy (Workspace attribute HitDebugDummy = true).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared:WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript)
local HitDebug = require(Shared:WaitForChild("Config"):WaitForChild("HitDebug") :: ModuleScript)
local Movement = require(Shared:WaitForChild("Config"):WaitForChild("Movement") :: ModuleScript)
local HitBoxes = require(Shared:WaitForChild("HitBoxes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local HitHistory = require(script.Parent:WaitForChild("HitHistory") :: ModuleScript)

local COLORS = {
	clientRay = Color3.fromRGB(0, 230, 255),
	serverRay = Color3.fromRGB(255, 220, 0),
	current = Color3.fromRGB(255, 50, 50),
	rewound = Color3.fromRGB(50, 255, 80),
	seen = Color3.fromRGB(60, 110, 255),
	impact = Color3.fromRGB(255, 255, 255),
	predicted = Color3.fromRGB(255, 0, 255),
	blocker = Color3.fromRGB(255, 140, 0),
}
local PAIR_TIMEOUT = 3 -- seconds to wait for the other half of a shot before logging what we have
local MATCH_TOLERANCE = 0.5 -- studs: a drawn position this close to the history counts as a time match
local MIN_REPORT_GAP = 0.2 -- seconds between reports of one kind from one player

export type ServerShot = {
	shooter: Player,
	character: Model,
	shotId: string,
	time: number,
	origin: Vector3,
	direction: Vector3,
	hitPosition: Vector3,
	hitPart: BasePart?,
	victim: Model?,
	reason: string,
}

type ClientShot = {
	time: number,
	origin: Vector3,
	direction: Vector3,
	predictedPosition: Vector3?,
	predictedPart: string?,
	predictedTarget: Model?,
	seen: { { target: Model, root: Vector3, boxes: { HitBoxes.Box } } },
}

type Pending = { server: ServerShot?, client: ClientShot?, created: number, player: Player }

local HitDebugService = {}

local pending: { [string]: Pending } = {}
local lastReport: { [Player]: { [string]: number } } = {}
local folder: Folder? = nil

-- Studio servers: everyone. Roblox servers (Team Test, live): the game's owner, AllowedUserIds, and the
-- IDs in ServerStorage's `HitDebugUserIds` attribute (kept in the place, not in Git). See Config/HitDebug.
function HitDebugService.activeFor(player: Player): boolean
	if not HitDebug.Enabled then return false end
	if RunService:IsStudio() or table.find(HitDebug.AllowedUserIds, player.UserId) then return true end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then return true end
	local list = ServerStorage:GetAttribute("HitDebugUserIds")
	if type(list) == "string" then
		for id in string.gmatch(list, "%d+") do
			if tonumber(id) == player.UserId then return true end
		end
	end
	return false
end

local function ms(seconds: number?): string
	return if seconds then string.format("%d ms", math.round(seconds * 1000)) else "?"
end

-- Prints on the server, and (if toPlayer) in that player's own Output too: in Team Test or a live
-- server the server's log is only in the F9 console, so testers would never see it.
local function output(player: Player, line: string, toPlayer: boolean?)
	if not HitDebug.Log then return end
	print(line)
	if toPlayer ~= false and player.Parent then
		Remotes.get("HitDebugLog"):FireClient(player, line)
	end
end

-- Drawing ------------------------------------------------------------------------------------------

local function drawFolder(): Folder
	if folder == nil or folder.Parent == nil then
		local f = Instance.new("Folder")
		f.Name = "HitDebug"
		f.Parent = Workspace
		folder = f
	end
	return folder :: Folder
end

local function drawPart(cframe: CFrame, size: Vector3, color: Color3, transparency: number, shape: Enum.PartType?)
	if not HitDebug.Draw then return end
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color, part.Transparency = color, transparency
	part.Shape = shape or Enum.PartType.Block
	part.Size, part.CFrame = size, cframe
	part.Parent = drawFolder()
	task.delay(HitDebug.DrawLifetime, function()
		part:Destroy()
	end)
end

local function drawRay(from: Vector3, to: Vector3, color: Color3)
	local length = (to - from).Magnitude
	if length < 0.01 then return end
	drawPart(CFrame.lookAt((from + to) / 2, to), Vector3.new(0.06, 0.06, length), color, 0.2)
end

local function drawBall(at: Vector3, color: Color3)
	drawPart(CFrame.new(at), Vector3.one * 0.4, color, 0, Enum.PartType.Ball)
end

local function drawBoxes(boxes: { HitBoxes.Box }, color: Color3)
	for _, box in boxes do
		drawPart(box.cframe, box.size, color, 0.75)
	end
end

-- Analysis -----------------------------------------------------------------------------------------

local function targetName(model: Model?): string
	if model == nil then return "nothing" end
	local player = Players:GetPlayerFromCharacter(model)
	return if player then player.Name else model.Name
end

local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude

-- What the server ray would have hit if every target were where the client drew it (rewound boxes).
local function rewoundResult(server: ServerShot, times: { [Model]: number }): (string, Vector3?)
	local bestDistance, bestBox, bestTarget = math.huge, nil, nil
	for target, t in times do
		if target == server.character then continue end
		local boxes = HitHistory.at(target, t)
		if boxes then
			drawBoxes(boxes, COLORS.rewound)
			local distance, box = HitBoxes.raycast(server.origin, server.direction, Combat.MaxRange, boxes)
			if distance and distance < bestDistance then
				bestDistance, bestBox, bestTarget = distance, box, target
			end
		end
	end
	if bestBox == nil then return "miss", nil end
	-- Walls still count, at their live positions.
	local exclude: { Instance } = { drawFolder() }
	for _, target in HitHistory.targets() do
		table.insert(exclude, target)
	end
	worldParams.FilterDescendantsInstances = exclude
	local wall = Workspace:Raycast(server.origin, server.direction * bestDistance, worldParams)
	if wall then
		drawPart(wall.Instance.CFrame, (wall.Instance :: BasePart).Size, COLORS.blocker, 0.6)
		return `blocked by {wall.Instance:GetFullName()}`, wall.Position
	end
	local at = server.origin + server.direction * bestDistance
	return `hit {targetName(bestTarget)}.{(bestBox :: HitBoxes.Box).name}`, at
end

local function analyse(id: string, entry: Pending)
	local server, client = entry.server, entry.client
	local parts = { `[HitDebug] shot {id}` }

	if server then
		table.insert(parts, `ping {ms(server.shooter:GetNetworkPing())}`)
		drawRay(server.origin, server.hitPosition, COLORS.serverRay)
		drawBall(server.hitPosition, COLORS.impact)
		for _, target in HitHistory.targets() do
			if target ~= server.character then
				local boxes = HitHistory.at(target, server.time)
				if boxes then
					drawBoxes(boxes, COLORS.current)
				end
			end
		end
	end

	if client then
		drawRay(client.origin, client.predictedPosition or client.origin + client.direction * Combat.MaxRange, COLORS.clientRay)
		if client.predictedPosition then
			drawBall(client.predictedPosition, COLORS.predicted)
		end
		for _, seen in client.seen do
			drawBoxes(seen.boxes, COLORS.seen)
		end
	end

	if server and client then
		table.insert(parts, `fired→server {ms(server.time - client.time)}`)
		local times: { [Model]: number } = {}
		local delays = {}
		for _, seen in client.seen do
			local t, distance = HitHistory.matchTime(seen.target, seen.root, client.time - Combat.SnapshotHistory, client.time + 0.05)
			if t and distance <= MATCH_TOLERANCE then
				times[seen.target] = t
				table.insert(delays, `{targetName(seen.target)} seen {ms(client.time - t)} old, rewind {ms(server.time - t)}`)
			else
				table.insert(delays, `{targetName(seen.target)} no time match ({string.format("%.2f", distance)} studs off)`)
			end
		end
		if #delays > 0 then
			table.insert(parts, table.concat(delays, "; "))
		end
		local originGap = (client.origin - server.origin).Magnitude
		local angle = math.deg(math.acos(math.clamp(client.direction:Dot(server.direction), -1, 1)))
		table.insert(parts, string.format("muzzle gap %.2f studs, aim gap %.2f°", originGap, angle))
		local predicted = if client.predictedTarget
			then `hit {targetName(client.predictedTarget)}.{client.predictedPart or "?"}`
			else "miss"
		table.insert(parts, `| client: {predicted}`)
		table.insert(parts, `| server: {server.reason}`)
		local rewound = rewoundResult(server, times)
		table.insert(parts, `| debug rewind check: {rewound}`)
	elseif server then
		table.insert(parts, `| server now: {server.reason} | (no client report)`)
	else
		table.insert(parts, "| client report only (server never saw this shot)")
	end

	output(entry.player, table.concat(parts, " "))
end

-- Called by ShotService for every shot it resolves.
function HitDebugService.onServerShot(shot: ServerShot)
	if not HitDebugService.activeFor(shot.shooter) then return end
	local entry = pending[shot.shotId] or { created = os.clock(), player = shot.shooter }
	entry.server = shot
	pending[shot.shotId] = entry
	if entry.client then
		pending[shot.shotId] = nil
		analyse(shot.shotId, entry)
	end
end

-- Client reports (debug only; never used for outcomes) -----------------------------------------------

local function isVector(v: any): boolean
	return typeof(v) == "Vector3" and v.Magnitude == v.Magnitude and v.Magnitude < 1e6
end

local function readBoxes(list: any): { HitBoxes.Box }?
	if type(list) ~= "table" or #list > #Combat.HitboxParts then return nil end
	local boxes = {}
	for _, item in list do
		if type(item) ~= "table" or type(item.name) ~= "string" or typeof(item.cframe) ~= "CFrame" or not isVector(item.size) then
			return nil
		end
		table.insert(boxes, { name = item.name, cframe = item.cframe, size = item.size })
	end
	return boxes
end

local function onShotReport(player: Player, data: any)
	local character = player.Character
	if character == nil or type(data) ~= "table" then return end
	local spawnIndex, shotCount = data.spawnIndex, data.shotCount
	if type(spawnIndex) ~= "number" or type(shotCount) ~= "number" or type(data.time) ~= "number" then return end
	if not isVector(data.origin) or not isVector(data.direction) then return end
	local seen = {}
	if type(data.seen) == "table" then
		for i, item in data.seen do
			if i > 16 then break end
			local boxes = type(item) == "table" and readBoxes(item.boxes)
			if boxes and typeof(item.target) == "Instance" and item.target:IsA("Model") and isVector(item.root) then
				table.insert(seen, { target = item.target, root = item.root, boxes = boxes })
			end
		end
	end
	local id = `{player.UserId}:{spawnIndex}:{shotCount}`
	local entry = pending[id] or { created = os.clock(), player = player }
	entry.client = {
		time = data.time,
		origin = data.origin,
		direction = (data.direction :: Vector3).Unit,
		predictedPosition = if isVector(data.predictedPosition) then data.predictedPosition else nil,
		predictedPart = if type(data.predictedPart) == "string" then data.predictedPart else nil,
		predictedTarget = if typeof(data.predictedTarget) == "Instance" and data.predictedTarget:IsA("Model") then data.predictedTarget else nil,
		seen = seen,
	}
	pending[id] = entry
	if entry.server then
		pending[id] = nil
		analyse(id, entry)
	end
end

local function median(values: { number }): number
	table.sort(values)
	return values[math.max(1, math.ceil(#values / 2))]
end

local function onProbeReport(player: Player, data: any)
	if type(data) ~= "table" or type(data.samples) ~= "table" then return end
	local delays: { [Model]: { number } } = {}
	for i, sample in data.samples do
		if i > HitDebug.ProbeMaxSamples then break end
		if type(sample) ~= "table" or type(sample.t) ~= "number" or not isVector(sample.root) then continue end
		local target = sample.target
		if typeof(target) ~= "Instance" or not target:IsA("Model") then continue end
		local t, distance = HitHistory.matchTime(target, sample.root, sample.t - Combat.SnapshotHistory, sample.t + 0.05)
		if t and distance <= MATCH_TOLERANCE then
			delays[target] = delays[target] or {}
			table.insert(delays[target], sample.t - t)
		end
	end
	if not HitDebug.Log then return end
	for target, list in delays do
		local sorted = table.clone(list)
		table.sort(sorted)
		output(player, string.format("[HitDebug] probe: %s draws %s %s in the past (min %s, max %s, n=%d, ping %s, fps %s)",
			player.Name, targetName(target), ms(median(list)), ms(sorted[1]), ms(sorted[#sorted]), #list,
			ms(player:GetNetworkPing()), if type(data.fps) == "number" then tostring(math.round(data.fps)) else "?"), false)
	end
end

local function onReport(player: Player, kind: any, data: any)
	if not HitDebugService.activeFor(player) or type(kind) ~= "string" then return end
	local times = lastReport[player] or {}
	lastReport[player] = times
	local now = os.clock()
	if kind == "shot" then
		-- Shots are already limited by the fire cooldown; just drop floods.
		if now - (times.shot or 0) < 0.05 then return end
		times.shot = now
		onShotReport(player, data)
	elseif kind == "probe" then
		if now - (times.probe or 0) < MIN_REPORT_GAP then return end
		times.probe = now
		onProbeReport(player, data)
	end
end

-- Target dummy (Studio only) -------------------------------------------------------------------------

local dummy: Model? = nil

local function removeDummy()
	if dummy then
		dummy:Destroy()
		dummy = nil
	end
end

local function spawnDummy()
	removeDummy()
	local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Characters"):FindFirstChild("Cowboy") :: Model?
	local anchor: BasePart? = nil
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			anchor = root
			break
		end
	end
	if template == nil or anchor == nil then
		warn("[HitDebug] Can't spawn the dummy: no Cowboy template or no player character")
		return
	end
	assert(anchor)
	local model = template:Clone()
	model.Name = "HitDebugDummy"
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local look = Vector3.new(anchor.CFrame.LookVector.X, 0, anchor.CFrame.LookVector.Z).Unit
	local start = anchor.Position + look * HitDebug.DummyDistance
	model:PivotTo(CFrame.lookAt(start, start - look) * root.CFrame:ToObjectSpace(model:GetPivot()))
	humanoid.WalkSpeed = Movement.WalkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	CollectionService:AddTag(model, HitHistory.DUMMY_TAG)
	model.Parent = Workspace
	dummy = model

	local right = look:Cross(Vector3.yAxis).Unit
	task.spawn(function()
		local side = 1
		local nextJump = os.clock() + HitDebug.DummyJumpEvery
		while dummy == model and model.Parent do
			humanoid:MoveTo(start + right * HitDebug.DummyStrafe * side)
			local legStarted = os.clock()
			while dummy == model and os.clock() - legStarted < HitDebug.DummyStrafe * 2 / Movement.WalkSpeed do
				if os.clock() >= nextJump then
					humanoid.Jump = true
					nextJump = os.clock() + HitDebug.DummyJumpEvery
				end
				task.wait()
			end
			side = -side
		end
	end)
	print("[HitDebug] dummy spawned " .. math.round(HitDebug.DummyDistance) .. " studs in front of " .. anchor.Parent.Name)
end

function HitDebugService.start()
	if not HitDebug.Enabled then return end
	Remotes.get("HitDebugReport").OnServerEvent:Connect(onReport)
	Players.PlayerRemoving:Connect(function(player)
		lastReport[player] = nil
	end)
	-- Tell each tester the server side is on, so a missing log means a real problem.
	local function greet(player: Player)
		if HitDebugService.activeFor(player) then
			output(player, `[HitDebug] server diagnostics on for {player.Name} ({if RunService:IsStudio() then "Studio server" else "allowed user ID"})`)
		end
	end
	Players.PlayerAdded:Connect(greet)
	for _, player in Players:GetPlayers() do
		greet(player)
	end

	-- Log shots whose other half never arrived.
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for id, entry in pending do
			if now - entry.created > PAIR_TIMEOUT then
				pending[id] = nil
				analyse(id, entry)
			end
		end
	end)

	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("HitDebugDummy"):Connect(function()
			if Workspace:GetAttribute("HitDebugDummy") == true then
				spawnDummy()
			else
				removeDummy()
			end
		end)
	end
end

return HitDebugService
