--!strict
-- Gives what each level brings (Config/LevelRewards; all code: adamtoal). Runs when a player's data has loaded and whenever their Level changes.
-- Saved: data.progress.rewarded = the last level whose Stars and cases were given. It changes in the same step as what it gives, so nothing is given twice.
-- Items need no such mark: whoever has the level and doesn't own the item gets it, also an item added to the config later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rewards = require(Shared:WaitForChild("Config"):WaitForChild("LevelRewards") :: ModuleScript) :: any
local LevelRewards = require(Shared:WaitForChild("LevelRewards") :: ModuleScript)
local Levels = require(Shared:WaitForChild("Levels") :: ModuleScript) :: any
local CaseService = require(script.Parent:WaitForChild("CaseService") :: ModuleScript)
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local ProgressService = require(script.Parent:WaitForChild("ProgressService") :: ModuleScript)

local RewardService = {}

-- Never yields.
local function give(player: Player)
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local data = profile.data
	local progress = ProgressService.of(data)
	local level = Levels.of(progress.xp)

	for _, item in Rewards.Items do
		local owned = if type(data.owned) == "table" then data.owned[item.Tab] else nil
		if level >= item.Level and not (type(owned) == "table" and owned[item.Item]) then LoadoutService.unlock(player, item.Tab, item.Item) end
	end

	local from, to = progress.rewarded, math.min(level, Rewards.LastLevel)
	if to <= from then return end
	progress.rewarded = to
	local cases: { [string]: number } = {}
	for n = from + 1, to do
		for _, reward in LevelRewards.at(n) do
			if reward.stars then progress.stars += reward.stars end
			if reward.case then cases[reward.case] = (cases[reward.case] or 0) + 1 end
		end
	end
	for caseId, count in cases do CaseService.give(player, data, caseId, count) end
	PlayerDataService.markDirty(player)
	ProgressService.publish(player)
end

function RewardService.start()
	local function watch(player: Player)
		player:GetAttributeChangedSignal("Level"):Connect(function() give(player) end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do watch(player) end
	PlayerDataService.onLoaded(give)
end

return RewardService
