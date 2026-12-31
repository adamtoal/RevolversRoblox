--!strict
-- Round state, shared by server and clients. RoundService (server) owns it and writes these attributes
-- on the `ReplicatedStorage.Round` folder; everyone else only reads them:
--   State: "Lobby" | "Countdown" | "Playing" | "Ended"
--   EndsAt: Workspace:GetServerTimeNow() when the current state ends (0 = no timer)
--   Waiting: true from the start of Playing until StartsAt (server time): the countdown on the map, everyone stands still
--   StartsAt: 0 while the match still waits for everyone to have the map
--   CowboysScore, SheriffsScore: kills this round
--   Mode: "TeamDeathmatch" | "FreeForAll" | "Bounty", of the match being played (or the last one)
--   Winner: once the round has ended the team name, without teams the winner's Participants.id, or "Draw"; "" otherwise
-- In Free-for-All and Bounty (Round.alone) everyone still has a team, but only as an outfit: ask Participants.enemies, never compare teams.
-- Safe to call inside the simulation: it never yields.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Round = {}

Round.FOLDER_NAME = "Round"

export type State = "Lobby" | "Countdown" | "Playing" | "Ended"
export type Mode = "TeamDeathmatch" | "FreeForAll" | "Bounty"

function Round.folder(): Instance?
	return ReplicatedStorage:FindFirstChild(Round.FOLDER_NAME)
end

function Round.state(): State
	local folder = Round.folder()
	local state = folder and folder:GetAttribute("State")
	return if type(state) == "string" then state :: State else "Lobby"
end

function Round.mode(): Mode
	local folder = Round.folder()
	local mode = folder and folder:GetAttribute("Mode")
	return if mode == "FreeForAll" or mode == "Bounty" then mode :: Mode else "TeamDeathmatch"
end

-- Everyone for themselves: no teams.
function Round.alone(): boolean
	return Round.mode() ~= "TeamDeathmatch"
end

-- What a card in the vote stands for (MapOption1.. on the folder, the MapVote remote): a map and a mode, "Outpost|FreeForAll".
function Round.option(map: string, mode: string): string
	return `{map}|{mode}`
end

function Round.readOption(option: string): (string, string)
	local parts = string.split(option, "|")
	return parts[1], parts[2] or "TeamDeathmatch"
end

-- The countdown on the map before the match begins (MatchStartController): nobody with a gun moves.
function Round.waiting(): boolean
	local folder = Round.folder()
	return folder ~= nil and folder:GetAttribute("Waiting") == true and Round.state() == "Playing"
end

-- Everyone is being put on the map, and when the match begins isn't known yet: the loading screens stay closed.
function Round.loading(): boolean
	local folder = Round.folder()
	return folder ~= nil and Round.waiting() and folder:GetAttribute("StartsAt") == 0
end

-- Seconds until the match begins; 0 once it has, and while that isn't known yet.
function Round.startsIn(): number
	local folder = Round.folder()
	return if folder and Round.waiting() then math.max((folder:GetAttribute("StartsAt") :: number) - Workspace:GetServerTimeNow(), 0) else 0
end

-- Firing and abilities (roll, double jump) only work while a match is being played. In the lobby
-- players have no gun anyway; after a match ends they keep it but can't use it.
function Round.frozen(): boolean
	return Round.state() ~= "Playing" or Round.waiting()
end

return Round
