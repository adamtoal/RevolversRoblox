--!strict
-- Every sound belongs to one of two groups, Music or Effects, so the Settings menu can turn each up, down and off.
-- A Sound that names no group joins Effects by itself; music has to be put in SoundService.Music.
-- The gunshots' own group (SoundService.Shots, which QuietShots turns down) sits inside Effects, and inside that only the
-- real gunshots (Assets.Effects.ShotSounds), not the footsteps: Gunshots. Ui/UiSounds play in Effects.MenuSounds. Both have their own slider.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Music = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Music") :: ModuleScript)
local Round = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Round") :: ModuleScript)
local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any

local SoundController = {}

local softer = 1
local applyMusic: (() -> ())? = nil

-- The music at this part of the loudness the player chose; 1 = normal again.
function SoundController.soften(part: number)
	if part == softer then return end
	softer = part
	if applyMusic then applyMusic() end
end

-- Match music while this player is in a running match, Lobby music otherwise; none during a loading screen, the countdown
-- before a match and the winner screen.
-- Every time music starts, and whenever a song ends, it is the next song's turn.
local function playMusic(group: SoundGroup)
	local me, round = Players.LocalPlayer, ReplicatedStorage:WaitForChild("Round")
	local loading = me:WaitForChild("PlayerGui"):WaitForChild("LoadingScreen") :: ScreenGui
	local sounds: { [string]: { Sound } } = {}
	local turn: { [string]: number } = {}
	local current: string?

	local function fade(sound: Sound, volume: number, seconds: number)
		local tween = TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Volume = volume })
		tween.Completed:Once(function(result)
			if volume == 0 and result == Enum.PlaybackState.Completed then sound:Stop() end
		end)
		tween:Play()
	end
	local function playNext(name: string)
		turn[name] = turn[name] % #sounds[name] + 1
		local sound = sounds[name][turn[name]]
		sound.Volume = 0
		sound:Play()
		fade(sound, Music.Tracks[name][turn[name]].Volume, Music.FadeIn)
	end

	for name, tracks in Music.Tracks do
		sounds[name], turn[name] = {}, math.random(#tracks)
		for i, track in tracks do
			local sound = Instance.new("Sound")
			sound.Name, sound.SoundId, sound.Volume, sound.SoundGroup = name .. "Music" .. i, `rbxassetid://{track.Id}`, 0, group
			sound.Parent = SoundService
			sound.Ended:Connect(function()
				if current == name then playNext(name) end
			end)
			sounds[name][i] = sound
		end
	end

	local function update()
		local state = round:GetAttribute("State")
		local wanted = if loading.Enabled then nil elseif me.Team == nil then "Lobby" elseif Round.waiting() then nil elseif state == "Playing" then "Match" elseif state == "Ended" then nil else "Lobby"
		if wanted == current then return end
		local old = current
		current = wanted
		if old then
			for _, sound in sounds[old] do
				if sound.IsPlaying then fade(sound, 0, Music.FadeOut) end
			end
		end
		if wanted then playNext(wanted) end
	end
	loading:GetPropertyChangedSignal("Enabled"):Connect(update)
	round:GetAttributeChangedSignal("Waiting"):Connect(update)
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
		local function apply()
			group.Volume = if PlayerSettings.get(name .. "On") then PlayerSettings.get(name) * (if name == "Music" then softer else 1) else 0
		end
		if name == "Music" then applyMusic = apply end
		PlayerSettings.follow(name, apply)
		PlayerSettings.follow(name .. "On", apply)
	end
	local shots = SoundService:FindFirstChild("Shots")
	if shots then shots.Parent = groups.Effects end
	for name, parent in { Gunshots = shots or groups.Effects, MenuSounds = groups.Effects } do
		local group = Instance.new("SoundGroup")
		group.Name, group.Parent = name, parent
		PlayerSettings.follow(name, function(volume: number) group.Volume = volume end)
	end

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
