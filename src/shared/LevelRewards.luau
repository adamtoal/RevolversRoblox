--!strict
-- The rewards of Config/LevelRewards as a list per level, for the server (RewardService, LoadoutService) and the screens.

local Rewards = require(script.Parent:WaitForChild("Config"):WaitForChild("LevelRewards") :: ModuleScript) :: any

export type Reward = { level: number, tab: string?, item: string?, case: string?, stars: number? } -- an item (tab and item), one case, or Stars

local LevelRewards = {}

local levels: { { Reward } } = {}
for level = 1, Rewards.LastLevel do levels[level] = {} end
for _, item in Rewards.Items do
	table.insert(levels[item.Level], { level = item.Level, tab = item.Tab, item = item.Item })
end
for level = 2, Rewards.LastLevel do -- everyone starts at 1
	if #levels[level] > 0 then continue end
	levels[level][1] = if table.find(Rewards.CaseLevels, level) then { level = level, case = Rewards.Case }
		else { level = level, stars = Rewards.FirstStars + level // Rewards.StarsEvery * Rewards.MoreStars }
end

function LevelRewards.at(level: number): { Reward }
	return levels[level] or {}
end

-- The level that gives an item, or nil when it isn't one of these.
function LevelRewards.levelOf(tab: string, itemName: string): number?
	for _, item in Rewards.Items do
		if item.Tab == tab and item.Item == itemName then return item.Level end
	end
	return nil
end

return LevelRewards
