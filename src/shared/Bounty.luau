--!strict
-- The Bounty mode's rules (Config/Bounty). RoundService keeps the attributes on everyone in the match:
--   Bounty: right now; BountyBest: the highest this match; BountyBefore: what it was before the last death.
-- Who is ahead: Shared/Standings.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent:WaitForChild("Config"):WaitForChild("Bounty") :: ModuleScript)

export type Kill = { lead: boolean, leaderDown: boolean, took: number, from: number, to: number, late: boolean } -- for the medals

local Bounty = {}

function Bounty.of(who: any): number
	return (who:GetAttribute("Bounty") or Config.Start) :: number
end

-- What a kill pays. streak: kills in a row, this one counted.
function Bounty.pay(streak: number): number
	return Config.Kill + if table.find(Config.Streaks, streak) then Config.Streak else 0
end

function Bounty.afterDeath(amount: number): number
	return math.max(math.floor(amount * Config.Keep / Config.Step) * Config.Step, Config.Start)
end

-- "$1,450"
function Bounty.text(amount: number): string
	local digits = tostring(math.round(amount)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. (digits:gsub("^,", ""))
end

function Bounty.on(): boolean
	local round = ReplicatedStorage:FindFirstChild("Round")
	return round ~= nil and round:GetAttribute("Mode") == "Bounty"
end

return Bounty
