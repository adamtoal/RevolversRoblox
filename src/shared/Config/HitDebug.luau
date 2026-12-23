--!strict
-- Developer-only hit registration diagnostics (Server/Services/HitDebugService, Client/Controllers/HitDebugController).
-- Only ever runs in Studio, or in a live server for the user IDs in AllowedUserIds. When it isn't
-- active, nothing is recorded, sent or drawn.
-- Runtime switches (set with the command bar or MCP, no code change needed):
--   Workspace attribute `HitDebugDummy` = true (server): spawns a target dummy that strafes and jumps.
--   Workspace attribute `HitDebugTestAim` = true (client): Studio test harness only, aims at the
--   dummy's torso so a measurement isn't spoiled by human aim. Never in a live game.

return table.freeze({
	Enabled = true, -- master switch while tuning hit registration; set false to turn every part off
	-- Who gets diagnostics on a Roblox server (Team Test or live); a Studio server needs nobody listed:
	--   the game's owner (game.CreatorId), automatically;
	--   user IDs in the ServerStorage attribute `HitDebugUserIds` (comma-separated). It's set in Studio
	--   and saved with the place, so no user ID goes into this public repo;
	--   user IDs here (keep empty in Git).
	-- Drawings in Workspace.HitDebug are seen by everyone on that server: test in Team Test or private servers.
	AllowedUserIds = table.freeze({} :: { number }),

	Log = true, -- one Output line per shot (server window)
	Draw = true, -- rays and boxes in Workspace.HitDebug
	DrawLifetime = 5, -- seconds each drawing stays

	-- Delay probe: how far in the past this client draws other characters.
	ProbeInterval = 1, -- seconds between batches sent to the server
	ProbeMaxSamples = 90, -- per batch (one per frame per target, oldest dropped)
	ProbeMinSpeed = 4, -- studs/s; slower targets are skipped (a still target matches any time)

	-- Target dummy.
	DummyDistance = 40, -- studs in front of the first player when it spawns
	DummyStrafe = 12, -- studs either side of its start
	DummyJumpEvery = 1.6, -- seconds

	-- Map vote test key (Client/Controllers/MapVoteTestController), Studio only, until adamtoal's vote UI exists:
	-- each press votes for the next offered map through the real MapVote remote.
	MapVoteKey = Enum.KeyCode.M,
})
