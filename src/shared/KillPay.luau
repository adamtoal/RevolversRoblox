--!strict
-- What one kill pays: more for every killstreak level reached (Config/Auras: 5, 10, 15 and 20 in a row), then times the VIP pass.
-- The server pays with this (ProgressService) and the text next to the crosshair shows it (Ui/KillReward), so the two always agree.
--   local xp, stars = KillPay.of(player, streak)  -- streak: kills in a row, this one counted

local Configs = script.Parent:WaitForChild("Config")
local Auras = require(Configs:WaitForChild("Auras") :: ModuleScript)
local Progress = require(Configs:WaitForChild("Progress") :: ModuleScript) :: any
local vipTimes = require(script.Parent:WaitForChild("Vip") :: ModuleScript)

local KillPay = {}

-- 0 below the first killstreak.
function KillPay.level(streak: number): number
	local level = 0
	for i, look in Auras.Levels do
		if streak >= look.Kills then level = i end
	end
	return level
end

function KillPay.of(player: Player, streak: number): (number, number)
	local more, times = KillPay.level(streak), vipTimes(player)
	return (Progress.KillXP + more * Progress.StreakXP) * times, (Progress.KillStars + more * Progress.StreakStars) * times
end

return KillPay
