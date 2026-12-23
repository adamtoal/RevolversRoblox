--!strict
-- Round state, shared by server and clients. RoundService (server) owns it and writes these attributes
-- on the `ReplicatedStorage.Round` folder; everyone else only reads them:
--   State: "Waiting" | "Countdown" | "Playing" | "Ended"
--   EndsAt: Workspace:GetServerTimeNow() when the current state ends (0 = no timer)
--   CowboysScore, SheriffsScore: kills this round
--   Winner: team name or "Draw" once the round has ended, "" otherwise
-- Safe to call inside the simulation: it never yields.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Round = {}

Round.FOLDER_NAME = "Round"

export type State = "Waiting" | "Countdown" | "Playing" | "Ended"

function Round.folder(): Instance?
	return ReplicatedStorage:FindFirstChild(Round.FOLDER_NAME)
end

function Round.state(): State
	local folder = Round.folder()
	local state = folder and folder:GetAttribute("State")
	return if type(state) == "string" then state :: State else "Waiting"
end

-- After a round ends nobody can fire or use abilities until the next round starts.
function Round.frozen(): boolean
	return Round.state() == "Ended"
end

return Round
