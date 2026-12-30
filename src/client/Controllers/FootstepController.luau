--!strict
-- Footsteps during a match, on this screen only: your own very quietly, and those of the nearest few others from where they are
-- (Config/Footsteps), so you can hear someone coming and from which side. Everyone counts, bots too.
-- A step comes every few studs someone covers on the ground; not while rolling.
-- They go through SoundService.Shots, so the kill and death sounds turn them down too (QuietShots).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Footsteps = require(Shared:WaitForChild("Config"):WaitForChild("Footsteps") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local vary = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Vary") :: ModuleScript) :: any

local GROUND_CHECK = 1.2 -- studs below the feet that still count as on the ground

type Walker = { last: Vector3, covered: number, clip: number }

local FootstepController = {}

local player = Players.LocalPlayer
local clips: { Sound } = {}
local walkers: { [BasePart]: Walker } = {}
local ground = RaycastParams.new()
ground.CollisionGroup = Participants.BODIES -- this group doesn't touch other bodies

-- at: nil for your own steps, which come from nowhere in particular.
local function play(walker: Walker, loud: number, at: Vector3?)
	walker.clip = (walker.clip + math.random(#clips - 1) - 1) % #clips + 1 -- never the same one twice in a row
	local sound = clips[walker.clip]:Clone()
	sound.Volume *= loud
	sound.PlaybackSpeed = vary()
	if at then
		local offset = (Workspace.CurrentCamera :: Camera).CFrame:PointToObjectSpace(at)
		local behind = math.max(offset.Unit.Z, 0) -- 0 beside or in front of you, 1 straight behind
		if behind > 0 then
			local dull = Instance.new("EqualizerSoundEffect")
			dull.LowGain, dull.MidGain, dull.HighGain = 0, Footsteps.BehindMid * behind, Footsteps.BehindHigh * behind
			dull.Parent = sound
		end
		local spot = Instance.new("Attachment")
		spot.Name = "Footstep"
		spot.Parent = Workspace.Terrain
		spot.WorldPosition = at
		sound.Parent = spot
		Debris:AddItem(spot, 1)
	else
		sound.Parent = SoundService
		Debris:AddItem(sound, 1)
	end
	sound:Play()
end

local function rootOf(who: Participants.Participant): (BasePart?, Humanoid?)
	local character = Participants.character(who)
	if character == nil or not character:IsDescendantOf(Workspace) or character:GetAttribute("Armed") ~= true then return nil, nil end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then return nil, nil end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?, humanoid
end

local function update()
	if player.Team == nil or Round.frozen() then
		table.clear(walkers)
		return
	end
	local ear = (Workspace.CurrentCamera :: Camera).CFrame.Position
	local due: { { root: BasePart, humanoid: Humanoid, walker: Walker, kind: string, distance: number, step: boolean } } = {}
	local seen: { [BasePart]: boolean } = {}
	for _, who in Participants.all() do
		local root, humanoid = rootOf(who)
		if root == nil or humanoid == nil then continue end
		seen[root] = true
		local position = root.Position
		local walker = walkers[root]
		if walker == nil then
			walker = { last = position, covered = 0, clip = 1 }
			walkers[root] = walker
		end
		local moved = ((position - walker.last) * Vector3.new(1, 0, 1)).Magnitude
		walker.last = position
		if moved < Footsteps.Teleport then walker.covered += moved end
		local step = walker.covered >= Footsteps.Stride
		if step then walker.covered %= Footsteps.Stride end
		local kind = if who == player then "Own" elseif Participants.enemies(player, who) then "Enemy" else "Teammate"
		table.insert(due, { root = root, humanoid = humanoid, walker = walker, kind = kind, distance = (position - ear).Magnitude, step = step })
	end
	for root in walkers do
		if not seen[root] then walkers[root] = nil end
	end

	table.sort(due, function(a, b) return a.distance < b.distance end)
	local left: { [string]: number } = { Own = 1, Enemy = Footsteps.Enemies, Teammate = Footsteps.Teammates }
	for _, item in due do
		if item.kind ~= "Own" and item.distance > Footsteps.Far then break end
		if left[item.kind] == 0 then continue end
		left[item.kind] -= 1
		if not item.step or time() < ((item.root:GetAttribute("AbilityEndsAt") :: number?) or 0) then continue end
		local legs = item.humanoid.HipHeight + item.root.Size.Y / 2
		ground.FilterDescendantsInstances = { item.root.Parent :: Instance }
		if Workspace:Raycast(item.root.Position, Vector3.new(0, -(legs + GROUND_CHECK), 0), ground) == nil then continue end
		play(item.walker, (Footsteps :: any)[item.kind], if item.kind == "Own" then nil else item.root.Position - Vector3.new(0, legs, 0))
	end
end

function FootstepController.start()
	local keep = Instance.new("Folder") -- never played themselves; they stay so the recordings stay loaded
	keep.Name = "Footsteps"
	for _, clip in Footsteps.Clips do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Volume = "Footstep", `rbxassetid://{clip.Id}`, 1 / clip.Peak
		sound.PlaybackRegionsEnabled, sound.PlaybackRegion = true, NumberRange.new(0, Footsteps.Length)
		sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, Footsteps.Near, Footsteps.Far
		sound.SoundGroup = SoundService:FindFirstChild("Shots", true) :: SoundGroup?
		sound.Parent = keep
		table.insert(clips, sound)
	end
	keep.Parent = SoundService
	Downloads.later(Downloads.MATCH, clips)
	RunService:BindToRenderStep("Footsteps", Enum.RenderPriority.Camera.Value + 5, update)
end

return FootstepController
