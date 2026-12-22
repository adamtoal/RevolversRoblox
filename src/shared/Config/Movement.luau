--!strict
-- Movement tuning. Distances and durations are placeholders until playtesting.

return table.freeze({
	-- Fixed running speed in studs/s. No sprint. 16 is the Roblox default.
	WalkSpeed = 16,

	-- One cooldown shared by double jump and roll. Brief said 2.5-3 s; shortened to 1.5 s in playtest
	-- (docs/ASSETS.md: the original's roll repeats every 1.2-1.5 s).
	SharedAbilityCooldown = 1.5,

	-- Placeholders, not decided. Adam needs jump height and roll distance before laying out maps.
	DoubleJumpHeight = 8,
	RollDistance = 14,
	RollDuration = 0.75,
	DodgeDistance = 14,
	DodgeDuration = 0.85, -- side roll (first person, moving sideways). Adam's call: 0.4 s was too quick for the animation
})
