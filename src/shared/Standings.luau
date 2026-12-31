--!strict
-- Who is ahead in a match, from everyone's RoundKills and RoundDeaths, in Bounty from their Bounty. For the modes without
-- teams: the result, the rewards and the screens.

local Bounty = require(script.Parent:WaitForChild("Bounty") :: ModuleScript)
local Match = require(script.Parent:WaitForChild("Config"):WaitForChild("Match") :: ModuleScript) :: any
local Participants = require(script.Parent:WaitForChild("Participants") :: ModuleScript)
local Round = require(script.Parent:WaitForChild("Round") :: ModuleScript)

local Standings = {}

function Standings.kills(who: Participants.Participant): number
	return (who:GetAttribute("RoundKills") or 0) :: number
end

-- What wins this mode, for the signs.
function Standings.goal(): string
	local cap = Match.ScoreCap[Round.mode()]
	return if cap then `First to {cap}` else "Top bounty wins"
end

-- Really ahead, not level. Equal bounties: more kills.
local function ahead(a: Participants.Participant, b: Participants.Participant): boolean
	if Bounty.on() and Bounty.of(a) ~= Bounty.of(b) then return Bounty.of(a) > Bounty.of(b) end
	return Standings.kills(a) > Standings.kills(b)
end

-- Everyone in the match: who is ahead first, then fewest deaths.
function Standings.list(): { Participants.Participant }
	local list = {}
	for _, who in Participants.all() do
		if Participants.team(who) then table.insert(list, who) end
	end
	table.sort(list, function(a, b)
		if ahead(a, b) then return true elseif ahead(b, a) then return false end
		local x, y = (a:GetAttribute("RoundDeaths") or 0) :: number, (b:GetAttribute("RoundDeaths") or 0) :: number
		if x ~= y then return x < y end
		return Participants.id(a) < Participants.id(b)
	end)
	return list
end

-- 1 for first. Who is level shares a place, and the next one is skipped: 1, 2, 2, 4.
function Standings.place(who: Participants.Participant): number
	local place = 1
	for _, other in Standings.list() do
		if ahead(other, who) then place += 1 end
	end
	return place
end

-- The one in first place, or nil when it is shared.
function Standings.leader(): Participants.Participant?
	local list = Standings.list()
	if list[1] == nil or (list[2] and not ahead(list[1], list[2])) then return nil end
	return list[1]
end

return Standings
