--!strict
-- Revolver combat tuning. Values from the design brief; all are tunable.

return table.freeze({
	-- Seconds from one shot until the revolver is ready again. No reload, unlimited ammo.
	FireCooldown = 0.75,

	-- Longest hitscan shot, in studs. Not decided yet; set high enough to cover a whole map.
	MaxRange = 1000,

	-- Length of the Fire animation (docs/ASSETS.md); it ends when the revolver is ready again. The first-person viewmodel shows the full recoil
	-- for this long after a shot.
	FireAnimationLength = 0.75,

	-- Character parts a shot can hit (docs/ASSETS.md). The 15 R15 body parts plus the hat, so a shot
	-- through the brim counts. Other cosmetics (hair, boots, belt...) and the revolver never block a shot.
	HitboxParts = table.freeze({
		"Head", "Hat", "UpperTorso", "LowerTorso",
		"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
		"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
	}),

	-- Seconds of past hitbox positions the server keeps (Server/Services/HitHistory).
	-- Longer than any rewind we'd allow, so a lookup never runs off the end.
	SnapshotHistory = 1,
	-- A root moving farther than this between two snapshots is a respawn or teleport: never blend across it.
	SnapshotTeleportDistance = 15,

	-- Lag compensation (Server/Services/ShotService). Measured 2026-12-22 (docs/DECISIONS.md):
	-- Team Test at ~27 ms ping needed 117-151 ms of rewind; Studio at 200 ms ping about 325 ms.
	-- Longest rewind allowed (seconds). Covers ~200 ms ping; a player on a worse connection has to lead
	-- targets a little, and nobody can be hit from further back than this.
	MaxRewind = 0.4,
	-- How much older than the shot a client's view of a target may be (interpolation + one-way delay).
	MaxViewDelay = 0.3,
	-- A reported target position must match the server's history this closely (studs), or the report
	-- for that target is ignored and DefaultViewDelay is used.
	ViewMatchTolerance = 1.5,
	-- Used when a target's position can't be matched: how far in the past players see each other.
	DefaultViewDelay = 0.05,
	-- The shooter's own gun position is taken from their report when it's this close (studs) to the
	-- server's copy of the gun. Measured gap: up to 2.1 studs while moving. Larger = server's gun.
	MaxOriginGap = 4,
	-- Seconds to wait for a shot's report before deciding it with the server's gun and a ping estimate.
	ShotReportTimeout = 0.3,
	-- Used without a report: the shot fired about (ping + this) before the server saw it.
	FallbackFireDelay = 0.07,
	-- Extra size added to every hitbox on each side (studs). 0 = exact body parts, no forgiveness.
	HitboxPadding = 0,
})
