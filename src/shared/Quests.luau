--!strict
-- Which daily quests and weekly bounties are up (lists in Config/Progress), when new ones come, and how far a player is.
-- Everyone gets the same ones. Each day or week takes one quest from every list; a list is shuffled, runs through once, and is shuffled again.
-- A day starts at midnight CST (UTC-6, all year), a week on Monday at midnight CST. The punch card uses the same days.

local Progress = require(script.Parent:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any

export type Quest = { Id: string, Text: string, Goal: number, Stars: number?, XP: number?, Picture: string? }

local DAY = 86400
local WEEK = 7 * DAY

local Quests = {}

-- now: os.time() on the server, Workspace:GetServerTimeNow() on a screen.
function Quests.day(now: number): number
	return (now - Progress.DayStarts) // DAY
end

function Quests.week(now: number): number
	return (Quests.day(now) - Progress.BountiesFrom) // 7
end

-- Seconds until the next day, and until the next week.
function Quests.dayLeft(now: number): number
	return DAY - (now - Progress.DayStarts) % DAY
end

function Quests.weekLeft(now: number): number
	return WEEK - (now - Progress.DayStarts - Progress.BountiesFrom * DAY) % WEEK
end

local function shuffled(count: number, seed: number): { number }
	local order = table.create(count)
	for i = 1, count do order[i] = i end
	Random.new(seed):Shuffle(order)
	return order
end

-- One from every list.
local function pick(lists: { { Quest } }, turn: number): { Quest }
	local found = {}
	for i, list in lists do
		local round = turn // #list
		local order = shuffled(#list, round * 100 + i)
		if #list > 2 and order[1] == shuffled(#list, (round - 1) * 100 + i)[#list] then order[1], order[2] = order[2], order[1] end -- not the same one twice in a row
		table.insert(found, list[order[turn % #list + 1]])
	end
	return found
end

function Quests.daily(day: number): { Quest }
	return pick(Progress.Quests, day)
end

function Quests.weekly(week: number): { Quest }
	return pick(Progress.Bounties, week)
end

-- What the player attributes Quests and Bounties hold: the day or week, then how far each one is. One attribute each, because Roblox only sends 1024 bytes of them per player.
function Quests.write(turn: number, quests: { Quest }, counts: { [string]: number }): string
	local parts = { tostring(turn) }
	for _, quest in quests do table.insert(parts, tostring(counts[quest.Id] or 0)) end
	return table.concat(parts, ",")
end

local function read(player: Player, name: string): { number }
	local text, parts = player:GetAttribute(name), {}
	if type(text) == "string" then
		for part in text:gmatch("%d+") do table.insert(parts, tonumber(part) :: number) end
	end
	return parts
end

-- The day, its quests and how far each is; nil until the player's data has loaded.
function Quests.readDaily(player: Player): (number?, { Quest }, { number })
	local parts = read(player, "Quests")
	local day = table.remove(parts, 1)
	return day, if day then Quests.daily(day) else {}, parts
end

function Quests.readWeekly(player: Player): (number?, { Quest }, { number })
	local parts = read(player, "Bounties")
	local week = table.remove(parts, 1)
	return week, if week then Quests.weekly(week) else {}, parts
end

return Quests
