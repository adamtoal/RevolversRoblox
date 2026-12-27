--!strict
-- Every sound belongs to one of two groups, Music or Effects, so the Settings menu can turn each up, down and off.
-- A Sound that names no group joins Effects by itself; music has to be put in SoundService.Music.
-- The gunshots' own group (SoundService.Shots, which QuietShots turns down) sits inside Effects.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Music = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Music") :: ModuleScript)
local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any

local SoundController = {}

-- Match music while this player is in a running match, Lobby music otherwise; none during the winner screen.
local function playMusic(group: SoundGroup)
	local me, round = Players.LocalPlayer, ReplicatedStorage:WaitForChild("Round")
	local sounds: { [string]: Sound } = {}
	for name, track in Music.Tracks do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Looped, sound.Volume, sound.SoundGroup = name .. "Music", `rbxassetid://{track.Id}`, true, 0, group
		sound.Parent = SoundService
		sounds[name] = sound
	end
	local current: string?
	local function update()
		local state = round:GetAttribute("State")
		local wanted = if me.Team == nil then "Lobby" elseif state == "Playing" then "Match" elseif state == "Ended" then nil else "Lobby"
		if wanted == current then return end
		current = wanted
		for name, sound in sounds do
			local on = name == wanted
			if on and not sound.IsPlaying then sound:Play() end
			local fade = TweenService:Create(sound, TweenInfo.new(if on then Music.FadeIn else Music.FadeOut, Enum.EasingStyle.Linear), { Volume = if on then Music.Tracks[name].Volume else 0 })
			fade.Completed:Once(function(result)
				if not on and result == Enum.PlaybackState.Completed then sound:Stop() end
			end)
			fade:Play()
		end
	end
	round:GetAttributeChangedSignal("State"):Connect(update)
	me:GetPropertyChangedSignal("Team"):Connect(update)
	update()
end

function SoundController.start()
	local groups: { [string]: SoundGroup } = {}
	for _, name in { "Music", "Effects" } do
		local group = Instance.new("SoundGroup")
		group.Name, group.Parent = name, SoundService
		groups[name] = group
		local function apply() group.Volume = if PlayerSettings.get(name .. "On") then PlayerSettings.get(name) else 0 end
		PlayerSettings.follow(name, apply)
		PlayerSettings.follow(name .. "On", apply)
	end
	local shots = SoundService:FindFirstChild("Shots")
	if shots then shots.Parent = groups.Effects end

	local function join(item: Instance)
		if item:IsA("Sound") and item.SoundGroup == nil then item.SoundGroup = groups.Effects end
	end
	for _, place in { Workspace, SoundService, Players.LocalPlayer:WaitForChild("PlayerGui") } :: { Instance } do
		place.DescendantAdded:Connect(join)
		for _, item in place:GetDescendants() do join(item) end
	end
	playMusic(groups.Music)
end

return SoundController
