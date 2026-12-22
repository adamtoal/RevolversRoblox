--!strict
-- Animation asset IDs, by the names in docs/ASSETS.md. Adam uploads, vrzxc pastes the IDs here.
-- Empty string = not uploaded yet; code must skip it instead of erroring.

return table.freeze({
	Hold = "rbxassetid://99063724363764", -- looping, right arm only, priority Action
	Fire = "rbxassetid://108977478060232", -- 0.5 s; play with track:Play(0) and priority Action3 so it shows during rolls
	DoubleJump = "rbxassetid://138793581152070",
	RollForward = "rbxassetid://72958491244758",
	RollBackward = "rbxassetid://131215033140776", -- first person, rolling backward; same length as RollForward
	DodgeLeft = "rbxassetid://135403957001086",
	DodgeRight = "rbxassetid://96838673077147",
})
