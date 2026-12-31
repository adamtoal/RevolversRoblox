--!strict
-- A whoosh every time the gun goes round while someone inspects it, on this screen only: your own, and others' from where they are.
-- The times are in Config/Animations (Whoosh), the recordings in Config/InspectSounds. Reads the attributes InspectMove and ShowOffEnds
-- that Simulation/Combat writes on the root; a shot or a roll moves ShowOffEnds to now, so the rest stays silent.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Animations = require(Shared:WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript)
local Config = require(Shared:WaitForChild("Config"):WaitForChild("InspectSounds") :: ModuleScript)
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)

local SAME = 0.3 -- seconds an inspect's end may shift (the server correcting it) and still be the same inspect
local LATE = 0.1 -- a whoosh this many seconds late is left out: someone just came into view

type Inspect = { endsAt: number, clip: number, done: number } -- done: how many of its whooshes are behind it

local InspectSoundController = {}

local inspects: { [BasePart]: Inspect } = {}
local sounds: { Sound } = {}
local lastClip = 0

local function play(index: number, root: BasePart?)
	local sound = sounds[index]:Clone()
	sound.Archivable = false -- a death's copy of the body leaves it out
	sound.Volume = (if root then Config.Others else Config.Own) / Config.Clips[index].Peak
	sound.PlaybackSpeed = 1 + (math.random() * 2 - 1) * Config.Vary
	sound.Parent = root or SoundService
	sound:Play()
	Debris:AddItem(sound, 1.5)
end

local function update()
	local me, camera = Players.LocalPlayer, Workspace.CurrentCamera
	for root in inspects do
		if not root:IsDescendantOf(Workspace) then inspects[root] = nil end
	end
	for _, who in Participants.all() do
		local character = Participants.character(who)
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local move: any = root and Animations.Inspect[root:GetAttribute("InspectMove") :: any]
		if root == nil or move == nil or move.Whoosh == nil then continue end
		local endsAt = (root:GetAttribute("ShowOffEnds") or 0) :: number
		if endsAt <= time() then continue end
		local inspect = inspects[root]
		if inspect == nil or math.abs(endsAt - inspect.endsAt) > SAME then
			lastClip = (lastClip + math.random(#sounds - 1) - 1) % #sounds + 1 -- never the same one twice in a row
			inspect = { endsAt = endsAt, clip = lastClip, done = 0 }
			inspects[root] = inspect
		end
		local clip = Config.Clips[inspect.clip]
		local late = move.Length - (endsAt - time()) - ((move.Whoosh[inspect.done + 1] or math.huge) - (clip.Loudest - clip.From)) -- it starts early, to be loudest as the barrel comes round
		if late < 0 then continue end
		inspect.done += 1
		if late > LATE then continue end
		if who == me then
			play(inspect.clip)
		elseif camera and (root.Position - camera.CFrame.Position).Magnitude < Config.Far then
			play(inspect.clip, root)
		end
	end
end

function InspectSoundController.start()
	local keep = Instance.new("Folder") -- never played themselves; they stay so the recordings stay loaded
	keep.Name = "InspectSounds"
	for i, clip in Config.Clips do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId = "Whoosh", `rbxassetid://{clip.Id}`
		sound.PlaybackRegionsEnabled, sound.PlaybackRegion = true, NumberRange.new(clip.From, clip.To)
		sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, Config.Near, Config.Far
		sound.SoundGroup = SoundService:FindFirstChild("Shots", true) :: SoundGroup? -- so the kill and death sounds turn it down too
		sound.Parent = keep
		sounds[i] = sound
	end
	keep.Parent = SoundService
	Downloads.later(Downloads.MATCH, sounds)
	RunService.Heartbeat:Connect(update)
end

return InspectSoundController
