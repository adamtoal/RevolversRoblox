--!strict
-- Every sound belongs to one of two groups, Music or Effects, so the Settings menu can turn each up, down and off.
-- A Sound that names no group joins Effects by itself; music has to be put in SoundService.Music.
-- The gunshots' own group (SoundService.Shots, which QuietShots turns down) sits inside Effects.

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any

local SoundController = {}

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
end

return SoundController
