--!strict
-- Round tuning. Values from the design brief; all are tunable.

return table.freeze({
	MaxPlayers = 8, -- tentative
	LobbyMinPlayers = 2, -- a match starts once this many players are on teams, with at least one on each team

	-- Kills needed to win. One kill = one point.
	ScoreCap = table.freeze({
		TeamDeathmatch = 45, -- brief says about 40-50
		FreeForAll = 30, -- for one player; Bounty has none, only the time
	}),

	PlayCooldown = 0.5, -- seconds between one player's presses of Play (server rate limit)
	Countdown = 25, -- seconds between enough players joining and the round starting; the map vote is open during it
	StartHold = 0.5, -- seconds from the end of the countdown to the loading screens: the dynamite in the saloon goes boom first
	Modes = table.freeze({ "TeamDeathmatch", "FreeForAll", "Bounty" }), -- offered in the vote, in this order
	MapVoteOptions = 3, -- maps with a mode offered in each vote (fewer if fewer exist); the one just played can be offered again
	MapVoteCooldown = 0.25, -- seconds between one player's votes (server rate limit)
	SpawnStreamTimeout = 2, -- seconds a spawn waits for the map to stream in around the spawn point
	-- Where someone appears (SpawnService): the farther the nearest enemy, the better.
	SpawnFar = 100, -- studs; farther than this is no better
	SpawnSeen = 0.35, -- an enemy who could see the spot counts as this much of their distance
	SpawnClose = 40, -- studs; an enemy this close (counted like that) by the time the map has streamed in there: another spot is picked
	SpawnAny = 10, -- studs a spot may be worse than the best one and still be picked, so it isn't predictable
	LobbyApart = 3.5, -- studs from anyone else in the saloon, while there is such a spot
	SpawnApart = 12, -- studs from anyone else, teammates too, while there is such a spot
	RoundDuration = table.freeze({ TeamDeathmatch = 210, FreeForAll = 300, Bounty = 300 }), -- seconds
	IntermissionDuration = 8, -- seconds the winner is shown before the next round
	RespawnDelay = 2.5, -- seconds; brief says about 2-3
	LoadWait = 60, -- seconds after which someone counts as loaded even if their game never said so
	EnterTime = 0.9, -- seconds the first spawn of a match waits for the loading screen to open: the gun flick starts then, and SpawnProtection lasts this much longer
	MapLoadWait = 6, -- seconds at most a match waits for the slowest device to have the map, and for someone still joining the game, so it starts for everyone at once. Less than GiveUp of the loading screen (ReplicatedFirst.First.Config)
	OpenLead = 0.25, -- seconds the start time is sent ahead, so it has reached everyone when the loading screens open
	IntroTime = 7, -- seconds everyone stands still while the camera flies over the map and it counts down (Config/MatchStart). Not part of RoundDuration
	SpawnProtection = 2, -- seconds; ends sooner with the player's first shot, not on movement
})
