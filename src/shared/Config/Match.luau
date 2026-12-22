--!strict
-- Round tuning. Values from the design brief; all are tunable.

return table.freeze({
	MaxPlayers = 8, -- tentative

	-- Kills needed to win. One kill = one point.
	ScoreCap = table.freeze({
		TeamDeathmatch = 45, -- brief says about 40-50
		FreeForAll = 20, -- not decided yet
	}),

	RoundDuration = 210, -- seconds; brief says about 3-4 minutes
	RespawnDelay = 2.5, -- seconds; brief says about 2-3
	SpawnProtection = 2, -- seconds; ends only when the timer runs out, not on movement
})
