--!strict
-- How bots vote for a map. Real players decide: once anyone voted, bots only pick maps that players picked, and never put a
-- map level with or above the players' favourite. With no player votes any map will do. MapService counts the votes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bots = require(Shared:WaitForChild("Config"):WaitForChild("Bots") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)

export type Counts = { [string]: number }

local Voter = {}

local random = Random.new()
local nextAt: { [Participants.Participant]: number } = {} -- when a bot next thinks about its vote; empty between votes

-- The maps a bot may vote for, given everyone else's votes: `real` from players, `total` from all.
function Voter.allowed(options: { string }, real: Counts, total: Counts): { string }
	local most = 0
	for _, name in options do most = math.max(most, real[name] or 0) end
	if most == 0 then return options end
	local allowed, top = {}, 0
	for _, name in options do
		if real[name] == most then
			table.insert(allowed, name)
			top = math.max(top, total[name] or 0)
		end
	end
	for _, name in options do
		local own = real[name] or 0
		if own > 0 and own < most and (total[name] or 0) + 1 < top then table.insert(allowed, name) end
	end
	return allowed
end

-- Every frame of a vote. count(except) gives the votes of everyone else; vote(bot, name) casts one.
function Voter.step(options: { string }, votes: { [any]: string }, count: (any) -> (Counts, Counts), vote: (any, string) -> ())
	local now = os.clock()
	for _, bot in Participants.bots() do
		local at = nextAt[bot]
		if at == nil then
			nextAt[bot] = now + random:NextNumber(Bots.VoteAfter[1], Bots.VoteAfter[2])
		elseif now >= at then
			nextAt[bot] = now + random:NextNumber(Bots.VoteAgain[1], Bots.VoteAgain[2])
			local allowed = Voter.allowed(options, count(bot))
			if votes[bot] == nil or not table.find(allowed, votes[bot]) then vote(bot, allowed[random:NextInteger(1, #allowed)]) end
		end
	end
end

function Voter.reset()
	table.clear(nextAt)
end

return Voter
