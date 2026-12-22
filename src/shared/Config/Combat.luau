--!strict
-- Revolver combat tuning. Values from the design brief; all are tunable.

return table.freeze({
	-- Seconds from one shot until the revolver is ready again. No reload, unlimited ammo.
	FireCooldown = 1.25,

	-- Longest hitscan shot, in studs. Not decided yet; set high enough to cover a whole map.
	MaxRange = 1000,

	-- Length of Adam's Fire animation (docs/ASSETS.md). The first-person viewmodel shows the full recoil
	-- for this long after a shot.
	FireAnimationLength = 0.5,
})
