--!strict
-- One number for all bots of this server, -1 (easiest) to 1 (hardest), 0 to start with. It moves one small step after a match,
-- by how the real players did, and never during one. Bots only get a little quicker or steadier; they never get help.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Bots") :: ModuleScript)

local Difficulty = { value = 0 }

-- The next value. Each player: kills and deaths of the match that just ended.
function Difficulty.after(value: number, players: { { kills: number, deaths: number } }): number
	local sum, count = 0, 0
	for _, player in players do
		local fights = player.kills + player.deaths
		if fights >= Bots.AdaptFights then sum, count = sum + player.kills / fights, count + 1 end
	end
	if count == 0 then return value end
	local share = sum / count
	local step = if share > Bots.AdaptAbove then Bots.AdaptStep elseif share < Bots.AdaptBelow then -Bots.AdaptStep else 0
	return math.clamp(value + step, -1, 1)
end

-- What reaction times and aiming mistakes are multiplied by.
function Difficulty.slowness(): number
	return 1 - Difficulty.value * Bots.AdaptStrength
end

return Difficulty
