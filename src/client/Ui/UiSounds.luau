--!strict
-- Plays a menu sound of Config/UiSounds: UiSounds.play("Click"). Never the same recording twice in a row when there are several.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiSounds") :: ModuleScript) :: any
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any

local UiSounds = {}

local random = Random.new()
local playedAt: { [string]: number } = {}
local lastTake: { [string]: number } = {}

-- higher: times the normal pitch.
function UiSounds.play(name: string, higher: number?)
	local sound = Config.Sounds[name]
	if os.clock() - (playedAt[name] or -math.huge) < sound.Gap then return end
	playedAt[name] = os.clock()

	local takes = sound.Takes
	local index = if #takes > 1 then random:NextInteger(1, #takes - 1) else 1
	if #takes > 1 and index >= (lastTake[name] or #takes) then index += 1 end
	lastTake[name] = index

	local pitch = (higher or 1) * (1 + random:NextNumber(-sound.Vary, sound.Vary))
	for _, layer in takes[index] do
		local clip = Instance.new("Sound")
		clip.Name, clip.SoundId, clip.Volume = "Ui" .. name, `rbxassetid://{layer.Id}`, sound.Loud * layer.Share / layer.Peak
		clip.PlaybackSpeed = layer.Speed * pitch
		clip.PlaybackRegionsEnabled, clip.PlaybackRegion = true, NumberRange.new(layer.From, layer.To)
		clip.SoundGroup = SoundService:FindFirstChild("MenuSounds", true) :: SoundGroup?
		clip.Parent = SoundService
		if layer.Wait > 0 then task.delay(layer.Wait, clip.Play, clip) else clip:Play() end
		Debris:AddItem(clip, layer.Wait + (layer.To - layer.From) / clip.PlaybackSpeed + 1)
	end
end

-- Seconds since one of these was last played.
function UiSounds.since(...: string): number
	local last = -math.huge
	for _, name in { ... } do last = math.max(last, playedAt[name] or last) end
	return os.clock() - last
end

-- Never played themselves; they stay so the recordings stay loaded, otherwise a sound after a pause is late.
function UiSounds.load()
	local keep, all, seen = Instance.new("Folder"), {}, {}
	keep.Name = "UiSoundsLoaded"
	for _, sound in Config.Sounds do
		for _, take in sound.Takes do
			for _, layer in take do
				if seen[layer.Id] then continue end
				seen[layer.Id] = true
				local clip = Instance.new("Sound")
				clip.SoundId, clip.Parent = `rbxassetid://{layer.Id}`, keep
				table.insert(all, clip)
			end
		end
	end
	keep.Parent = SoundService
	Downloads.later(Downloads.MATCH, all) -- first in line: the first thing someone does in the saloon is point at a button
end

return UiSounds
