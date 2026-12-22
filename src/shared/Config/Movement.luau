--!strict
-- Movement tuning. Distances and durations are placeholders until playtesting.

return table.freeze({
	-- Fixed running speed in studs/s. No sprint. 16 is the Roblox default.
	WalkSpeed = 16,

	-- One cooldown shared by double jump, roll and both dodges. Brief says 2.5-3 s;
	-- docs/ASSETS.md notes the roll may need to repeat faster. Test both.
	SharedAbilityCooldown = 2.75,

	-- Placeholders, not decided. Adam needs jump height and roll distance before laying out maps.
	DoubleJumpHeight = 8,
	RollDistance = 14,
	RollDuration = 0.75,
	DodgeDistance = 14,
	DodgeDuration = 0.85, -- Adam's call: 0.4 s was too quick for the animation
})
