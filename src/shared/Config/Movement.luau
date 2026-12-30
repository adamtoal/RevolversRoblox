--!strict
-- Movement tuning. Distances and durations are placeholders until playtesting.

return table.freeze({
	-- Fixed running speed in studs/s. No sprint. 16 is the Roblox default.
	WalkSpeed = 16,
	JumpPower = 50, -- the normal jump, also the Roblox default

	-- One cooldown shared by double jump and roll. Brief said 2.5-3 s; shortened to 1.5 s in playtest
	-- (docs/ASSETS.md: the original's roll repeats every 1.2-1.5 s).
	SharedAbilityCooldown = 1.5,

	-- Placeholder, not decided. Adam needs jump height and roll distance before laying out maps.
	DoubleJumpHeight = 8,

	-- Speed while rolling, in studs/s (running is WalkSpeed). You can steer mid-roll and keep running
	-- after it. Roll distance = RollSpeed x duration: 21 studs forward, about 24 sideways.
	RollSpeed = 28,
	RollDuration = 0.75, -- forward roll; matches Adam's animation
	DodgeDuration = 0.85, -- side roll (first person, moving sideways); matches Adam's animation

	-- Maps without ladders. Roblox takes stacked logs, shelves and door frames for one and throws the character up and down the wall.
	NoClimb = table.freeze({ TradingPost = true } :: { [string]: boolean }),
})
