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

	-- You can climb only with a real ladder (a TrussPart) inside this box around you. Roblox also takes ledges, crates, tables
	-- and stacked logs for one, and throws the character (and the camera with it) up and down in front of them.
	LadderBox = Vector3.new(6, 8, 6),

	-- Running into something low jumps onto or over it by itself. Studs, from the ground you stand on.
	AutoJump = table.freeze({
		Step = 2, -- lower than this you just walk up
		Rise = 5.5, -- higher than this a jump doesn't reach (it goes up 6.4)
		Reach = 1.4, -- from your middle; your body itself is 0.5 deep
		Straight = 0.6, -- how squarely you must run into it, 0-1: brushing along a wall is no reason to jump
		Beyond = table.freeze({ 1.5, 3.5, 6 }), -- there must be ground at each of these distances past its front...
		Drop = 3, -- ...no deeper than this, so nobody hops over a railing or off a roof
		Press = 0.15, -- seconds the jump button counts as pressed. Pressing it yourself in that time is no double jump: you both meant the same one
	}),
})
