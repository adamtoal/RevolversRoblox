--!strict
-- Round tuning. Values from the design brief; all are tunable.

return table.freeze({
	MaxPlayers = 8, -- tentative
	LobbyMinPlayers = 2, -- a match starts once this many players are on teams, with at least one on each team

	-- Kills needed to win. One kill = one point.
	ScoreCap = table.freeze({
		TeamDeathmatch = 45, -- brief says about 40-50
		FreeForAll = 20, -- not decided yet
	}),

	Countdown = 5, -- seconds between enough players joining and the round starting
	RoundDuration = 210, -- seconds; brief says about 3-4 minutes
	IntermissionDuration = 8, -- seconds the winner is shown before the next round
	RespawnDelay = 2.5, -- seconds; brief says about 2-3
	SpawnProtection = 2, -- seconds; ends only when the timer runs out, not on movement
})
