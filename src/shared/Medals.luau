--!strict
-- Which medals a kill earns (Config/Medals). Only remembers and decides, touches nothing in the game, so it can be tested alone:
-- one tracker per match, told about every kill in order.

local Bounties = require(script.Parent:WaitForChild("Config"):WaitForChild("Bounty") :: ModuleScript)
local Bounty = require(script.Parent:WaitForChild("Bounty") :: ModuleScript)
local Config = require(script.Parent:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any

export type Kill = { distance: number, inAir: boolean, rolled: boolean, victimInAir: boolean, bounty: Bounty.Kill? } -- bounty: only in that mode
type Life = { times: { number }, run: number, killer: any }

local Medals = {}

-- How often a player has earned each: attributes named like the Id on this folder in the player (ProgressService writes them).
-- Not on the player: Roblox allows 1024 bytes of attributes on one object, and 50 characters in one text.
Medals.FOLDER = "MedalCounts"

function Medals.count(player: Player, id: string): number
	local folder = player:FindFirstChild(Medals.FOLDER)
	return (folder and folder:GetAttribute(id) or 0) :: number
end
Medals.__index = Medals

function Medals.new()
	return setmetatable({ lives = {} :: { [any]: Life }, started = false }, Medals)
end

function Medals.forget(self: any, who: any)
	self.lives[who] = nil
end

local function life(self: any, who: any): Life
	local found = self.lives[who]
	if not found then
		found = { times = {}, run = 0, killer = nil }
		self.lives[who] = found
	end
	return found
end

-- The ids of the medals `killer` gets, rarest first, Config.Most at most.
function Medals.kill(self: any, killer: any, victim: any, how: Kill, now: number): { string }
	local mine, theirs = life(self, killer), life(self, victim)
	mine.run += 1
	table.insert(mine.times, now)
	local times, count = mine.times, #mine.times
	local triple = count >= 3 and now - times[count - 2] <= Config.TripleTime

	local bounty = how.bounty
	local earned: { [string]: boolean } = {
		FirstBlood = not self.started,
		TripleKill = triple,
		DoubleKill = not triple and count >= 2 and now - times[count - 1] <= Config.DoubleTime,
		Bloodthirsty = mine.run == Config.Bloodthirsty,
		Unstoppable = mine.run == Config.Unstoppable,
		StoneCold = mine.run == Config.StoneCold,
		LivingLegend = mine.run == Config.LivingLegend,
		OutOfLuck = theirs.run >= Config.OutOfLuck,
		Payback = mine.killer == victim,
		AirKill = how.inAir,
		SkeetShot = how.victimInAir,
		Tumbleweed = how.rolled,
		Longshot = how.distance >= Config.LongshotRange,
		PointBlank = how.distance <= Config.PointBlankRange,
		MostWanted = bounty ~= nil and bounty.lead and not bounty.late,
		EleventhHour = bounty ~= nil and bounty.lead and bounty.late,
		BountyCollected = bounty ~= nil and bounty.leaderDown,
		HighwayRobbery = bounty ~= nil and bounty.took >= Bounties.Robbery,
		BigScore = bounty ~= nil and bounty.from < Bounties.BigScore and bounty.to >= Bounties.BigScore,
	}

	self.started = true
	if triple then table.clear(times) end -- the next kill starts a new set
	if mine.killer == victim then mine.killer = nil end
	theirs.run, theirs.killer = 0, killer
	table.clear(theirs.times)

	local list = {}
	for _, medal in Config.List do
		if earned[medal.Id] and #list < Config.Most then table.insert(list, medal.Id) end
	end
	return list
end

return Medals
