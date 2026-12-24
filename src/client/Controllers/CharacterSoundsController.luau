--!strict
-- Silences Roblox's default walk, jump, landing and death ("oof") sounds on every character, on this screen.
-- Roblox's own script puts them in each HumanoidRootPart and sets their volume as they play, so the recording itself is
-- taken out instead. Climbing, falling and swimming keep theirs.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local SILENT = { Running = true, Jumping = true, Landing = true, Died = true }

local CharacterSoundsController = {}

local function silence(item: Instance)
	if not SILENT[item.Name] or item.Parent == nil or item.Parent.Name ~= "HumanoidRootPart" then return end
	if item:IsA("Sound") then
		item.SoundId = ""
	elseif item:IsA("AudioPlayer") then
		(item :: any).Asset = ""
	end
end

function CharacterSoundsController.start()
	Workspace.DescendantAdded:Connect(silence)
	for _, player in Players:GetPlayers() do
		if player.Character then
			for _, item in player.Character:GetDescendants() do silence(item) end
		end
	end
end

return CharacterSoundsController
