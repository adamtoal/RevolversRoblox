--!strict
-- Who is ahead in a match, from everyone's RoundKills and RoundDeaths. For Free-for-All: the result, the rewards and the screens.

local Participants = require(script.Parent:WaitForChild("Participants") :: ModuleScript)

local Standings = {}

function Standings.kills(who: Participants.Participant): number
	return (who:GetAttribute("RoundKills") or 0) :: number
end

-- Everyone in the match: most kills first, then fewest deaths.
function Standings.list(): { Participants.Participant }
	local list = {}
	for _, who in Participants.all() do
		if Participants.team(who) then table.insert(list, who) end
	end
	table.sort(list, function(a, b)
		local x, y = Standings.kills(a), Standings.kills(b)
		if x ~= y then return x > y end
		x, y = (a:GetAttribute("RoundDeaths") or 0) :: number, (b:GetAttribute("RoundDeaths") or 0) :: number
		if x ~= y then return x < y end
		return Participants.id(a) < Participants.id(b)
	end)
	return list
end

-- 1 for first. Equal kills share a place, and the next one is skipped: 1, 2, 2, 4.
function Standings.place(who: Participants.Participant): number
	local place = 1
	for _, other in Standings.list() do
		if Standings.kills(other) > Standings.kills(who) then place += 1 end
	end
	return place
end

-- The one in first place, or nil when it is shared.
function Standings.leader(): Participants.Participant?
	local list = Standings.list()
	if list[1] == nil or (list[2] and Standings.kills(list[1]) == Standings.kills(list[2])) then return nil end
	return list[1]
end

return Standings
