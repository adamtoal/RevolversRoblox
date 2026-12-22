--!strict
-- Animation asset IDs, by the names in docs/ASSETS.md. Adam uploads, vrzxc pastes the IDs here.
-- Empty string = not uploaded yet; code must skip it instead of erroring.

return table.freeze({
	Hold = "", -- looping, upper body only
	Fire = "", -- has a `Shot` marker
	DoubleJump = "",
	RollForward = "",
	DodgeLeft = "",
	DodgeRight = "",
})
