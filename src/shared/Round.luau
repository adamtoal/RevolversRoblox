--!strict
-- Round state, shared by server and clients. RoundService (server) owns it and writes these attributes
-- on the `ReplicatedStorage.Round` folder; everyone else only reads them:
--   State: "Lobby" | "Countdown" | "Playing" | "Ended"
--   EndsAt: Workspace:GetServerTimeNow() when the current state ends (0 = no timer)
--   CowboysScore, SheriffsScore: kills this round
--   Winner: team name or "Draw" once the round has ended, "" otherwise
-- Safe to call inside the simulation: it never yields.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Round = {}

Round.FOLDER_NAME = "Round"

export type State = "Lobby" | "Countdown" | "Playing" | "Ended"

function Round.folder(): Instance?
	return ReplicatedStorage:FindFirstChild(Round.FOLDER_NAME)
end

function Round.state(): State
	local folder = Round.folder()
	local state = folder and folder:GetAttribute("State")
	return if type(state) == "string" then state :: State else "Lobby"
end

-- Firing and abilities (roll, double jump) only work while a match is being played. In the lobby
-- players have no gun anyway; after a match ends they keep it but can't use it.
function Round.frozen(): boolean
	return Round.state() ~= "Playing"
end

return Round
