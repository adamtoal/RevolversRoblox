--!strict
-- Which three weekly bounties a week has (Config/Progress.Bounties), and how far a player is. Weeks start on Monday, midnight UTC; week 0 began on 2026-12-28.

local Progress = require(script.Parent:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any

export type Bounty = { Id: string, Text: string, Goal: number, XP: number }

local WEEK = 7 * Progress.DaySeconds
local START = Progress.BountiesFrom * Progress.DaySeconds

local Bounties = {}

function Bounties.week(now: number): number
	return (now - START) // WEEK
end

-- Seconds until the next three.
function Bounties.left(now: number): number
	return WEEK - (now - START) % WEEK
end

-- One from each list, the next one each week. The lists have different lengths, so the same three rarely meet.
function Bounties.of(week: number): { Bounty }
	local found = {}
	for _, list in Progress.Bounties do table.insert(found, list[week % #list + 1]) end
	return found
end

-- The player attribute Bounties: the week, then how far each one is. One attribute, because Roblox only sends 1024 bytes of them per player.
function Bounties.write(week: number, counts: { [string]: number }): string
	local parts = { tostring(week) }
	for _, bounty in Bounties.of(week) do table.insert(parts, tostring(counts[bounty.Id] or 0)) end
	return table.concat(parts, ",")
end

-- The week and how far each of its bounties is, in order; nil until the player's data has loaded.
function Bounties.read(player: Player): (number?, { number })
	local text = player:GetAttribute("Bounties")
	if type(text) ~= "string" then return nil, {} end
	local parts = {}
	for part in text:gmatch("%d+") do table.insert(parts, tonumber(part) :: number) end
	return table.remove(parts, 1), parts
end

return Bounties
