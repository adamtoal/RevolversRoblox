--!strict
-- XP to level, for the server (ProgressService) and the screens that show it. Amounts: Config/Progress.

local Progress = require(script.Parent:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any

local Levels = {}

-- The level, the XP already earned towards the next one, and how much that takes.
function Levels.of(xp: number): (number, number, number)
	local level, needed = 1, Progress.FirstLevelXP
	while xp >= needed do
		xp -= needed
		level += 1
		needed += Progress.MoreXPPerLevel
	end
	return level, xp, needed
end

-- All the XP it takes to reach a level.
function Levels.total(level: number): number
	return (level - 1) * Progress.FirstLevelXP + (level - 1) * (level - 2) // 2 * Progress.MoreXPPerLevel
end

return Levels
