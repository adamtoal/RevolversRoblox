--!strict
-- How many times the Stars and XP of kills, matches and wins this player gets: the VIP pass doubles them (Config/Progress).
-- The attribute VIP is only ever set by the server (ShopService). Quests, bounties, the punch card, level rewards and bought Stars are never doubled.

local Progress = require(script.Parent:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any

return function(player: Player): number
	return if player:GetAttribute("VIP") then Progress.VipTimes else 1
end
