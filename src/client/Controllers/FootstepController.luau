--!strict
-- Footsteps, jumps and rolls during a match, on this screen only: your own very quietly, and those of the nearest few others from
-- where they are (Config/Footsteps), so you can hear someone coming and from which side. Everyone counts, bots too.
-- A step comes every few studs someone covers on the ground; not while rolling. Rolls and double jumps are read from the attributes
-- the simulation writes on the root (AbilityEndsAt, DoubleJumpUsed); a first jump from going up fast with nothing underfoot.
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
local RISE_RATE = 20 -- per second: smooths how fast others go up, because their position comes in steps
local SCALE = 0.1 -- the templates are kept this much quieter: a Sound's Volume stops at 10, and these are quiet recordings
local AGAIN = 0.4 -- seconds: a roll or double jump sooner than this after the last is a rollback, not a new one

type Walker = {
	last: Vector3, covered: number, clip: number,
	rise: number, -- studs/s upwards
	jumped: boolean, -- since they last stood on the ground
	doubled: boolean, doubledAt: number,
	rollEnds: number,
}
type Item = { root: BasePart, humanoid: Humanoid, walker: Walker, kind: string, distance: number, step: boolean, move: string? }

local FootstepController = {}

local player = Players.LocalPlayer
local clips: { Sound } = {}
local moves: { [string]: Sound } = {}
local walkers: { [BasePart]: Walker } = {}
local ground = RaycastParams.new()
ground.CollisionGroup = Participants.BODIES -- this group doesn't touch other bodies

-- from: nil for your own, which come from nowhere in particular.
local function play(template: Sound, loud: number, from: BasePart?)
	local sound = template:Clone()
	sound.Archivable = false -- a death's copy of the body leaves it out
	sound.Volume *= loud / SCALE
	sound.PlaybackSpeed = vary()
	if from then
		local offset = (Workspace.CurrentCamera :: Camera).CFrame:PointToObjectSpace(from.Position)
		local behind = math.max(offset.Unit.Z, 0) -- 0 beside or in front of you, 1 straight behind
		if behind > 0 then
			local dull = Instance.new("EqualizerSoundEffect")
			dull.LowGain, dull.MidGain, dull.HighGain = 0, Footsteps.BehindMid * behind, Footsteps.BehindHigh * behind
			dull.Parent = sound
		end
	end
	sound.Parent = from or SoundService
	sound:Play()
	Debris:AddItem(sound, 1.5)
end

local function onGround(root: BasePart, humanoid: Humanoid): boolean
	ground.FilterDescendantsInstances = { root.Parent :: Instance }
	return Workspace:Raycast(root.Position, Vector3.new(0, -(humanoid.HipHeight + root.Size.Y / 2 + GROUND_CHECK), 0), ground) ~= nil
end

-- "Roll", "DoubleJump" or "Jump" when one begins this frame.
local function newMove(walker: Walker, root: BasePart, humanoid: Humanoid): string?
	local rollEnds = (root:GetAttribute("AbilityEndsAt") :: number?) or 0
	local rolled = rollEnds > walker.rollEnds + AGAIN and time() < rollEnds
	walker.rollEnds = math.max(walker.rollEnds, rollEnds)

	local doubled = root:GetAttribute("DoubleJumpUsed") == true
	local doubleJumped = doubled and not walker.doubled and os.clock() - walker.doubledAt > AGAIN
	walker.doubled = doubled
	if doubleJumped then walker.doubledAt, walker.jumped = os.clock(), true end

	local jumped = false
	if walker.jumped then
		if walker.rise < 1 and onGround(root, humanoid) then walker.jumped = false end
	elseif not doubled and walker.rise > Footsteps.JumpSpeed and not onGround(root, humanoid) then
		walker.jumped, jumped = true, true
	end
	return if rolled then "Roll" elseif doubleJumped then "DoubleJump" elseif jumped then "Jump" else nil
end

local function rootOf(who: Participants.Participant): (BasePart?, Humanoid?)
	local character = Participants.character(who)
	if character == nil or not character:IsDescendantOf(Workspace) or character:GetAttribute("Armed") ~= true then return nil, nil end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then return nil, nil end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?, humanoid
end

local function update(deltaTime: number)
	if player.Team == nil or Round.frozen() then
		table.clear(walkers)
		return
	end
	local ear = (Workspace.CurrentCamera :: Camera).CFrame.Position
	local due: { Item } = {}
	local seen: { [BasePart]: boolean } = {}
	for _, who in Participants.all() do
		local root, humanoid = rootOf(who)
		if root == nil or humanoid == nil then continue end
		seen[root] = true
		local position = root.Position
		local walker = walkers[root]
		if walker == nil then
			walker = {
				last = position, covered = 0, clip = 1, rise = 0, jumped = false,
				doubled = root:GetAttribute("DoubleJumpUsed") == true, doubledAt = 0,
				rollEnds = (root:GetAttribute("AbilityEndsAt") :: number?) or 0,
			}
			walkers[root] = walker
		end
		local moved = position - walker.last
		walker.last = position
		if moved.Magnitude < Footsteps.Teleport then
			walker.covered += (moved * Vector3.new(1, 0, 1)).Magnitude
			walker.rise = if who == player then root.AssemblyLinearVelocity.Y else walker.rise + (moved.Y / deltaTime - walker.rise) * math.min(1, deltaTime * RISE_RATE)
		end
		local step = walker.covered >= Footsteps.Stride
		if step then walker.covered %= Footsteps.Stride end
		local kind = if who == player then "Own" elseif Participants.enemies(player, who) then "Enemy" else "Teammate"
		table.insert(due, { root = root, humanoid = humanoid, walker = walker, kind = kind, distance = (position - ear).Magnitude, step = step, move = newMove(walker, root, humanoid) })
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
		local walker, own = item.walker, item.kind == "Own"
		local from = if own then nil else item.root
		if item.move then play(moves[item.move], if own then Footsteps.OwnMove else (Footsteps :: any)[item.kind], from) end
		if not item.step or time() < walker.rollEnds or not onGround(item.root, item.humanoid) then continue end
		walker.clip = (walker.clip + math.random(#clips - 1) - 1) % #clips + 1 -- never the same one twice in a row
		play(clips[walker.clip], (Footsteps :: any)[item.kind], from)
	end
end

function FootstepController.start()
	local keep = Instance.new("Folder") -- never played themselves; they stay so the recordings stay loaded
	keep.Name = "Footsteps"
	local all: { Sound } = {}
	local function make(name: string, clip: { Id: number, Peak: number }, first: number, last: number): Sound
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Volume = name, `rbxassetid://{clip.Id}`, SCALE / clip.Peak
		sound.PlaybackRegionsEnabled, sound.PlaybackRegion = true, NumberRange.new(first, last)
		sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, Footsteps.Near, Footsteps.Far
		sound.SoundGroup = SoundService:FindFirstChild("Shots", true) :: SoundGroup?
		sound.Parent = keep
		table.insert(all, sound)
		return sound
	end
	for _, clip in Footsteps.Clips do table.insert(clips, make("Footstep", clip, 0, Footsteps.Length)) end
	for name, clip in Footsteps.Moves do moves[name] = make(name, clip, clip.From, clip.To) end
	keep.Parent = SoundService
	Downloads.later(Downloads.MATCH, all)
	RunService:BindToRenderStep("Footsteps", Enum.RenderPriority.Camera.Value + 5, update)
end

return FootstepController
