--!strict
-- Round state, shared by server and clients. RoundService (server) owns it and writes these attributes
-- on the `ReplicatedStorage.Round` folder; everyone else only reads them:
--   State: "Lobby" | "Countdown" | "Playing" | "Ended"
--   EndsAt: Workspace:GetServerTimeNow() when the current state ends (0 = no timer)
--   CowboysScore, SheriffsScore: kills this round
--   Mode: "TeamDeathmatch" | "FreeForAll", of the match being played (or the last one)
--   Winner: once the round has ended the team name, in Free-for-All the winner's Participants.id, or "Draw"; "" otherwise
-- In Free-for-All everyone still has a team, but only as an outfit: ask Participants.enemies, never compare teams.
-- Safe to call inside the simulation: it never yields.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Round = {}

Round.FOLDER_NAME = "Round"

export type State = "Lobby" | "Countdown" | "Playing" | "Ended"
export type Mode = "TeamDeathmatch" | "FreeForAll"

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
	return if folder and folder:GetAttribute("Mode") == "FreeForAll" then "FreeForAll" else "TeamDeathmatch"
end

-- What a card in the vote stands for (MapOption1.. on the folder, the MapVote remote): a map and a mode, "Outpost|FreeForAll".
function Round.option(map: string, mode: string): string
	return `{map}|{mode}`
end

function Round.readOption(option: string): (string, string)
	local parts = string.split(option, "|")
	return parts[1], parts[2] or "TeamDeathmatch"
end

-- Firing and abilities (roll, double jump) only work while a match is being played. In the lobby
-- players have no gun anyway; after a match ends they keep it but can't use it.
function Round.frozen(): boolean
	return Round.state() ~= "Playing"
end

return Round
