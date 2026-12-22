--!strict
-- Camera and view tuning. Client-only visuals; nothing here affects hit checks.

return table.freeze({
	FieldOfView = 70,

	-- Third person: camera position relative to the head, in camera space (right, up, back).
	ShoulderOffset = Vector3.new(2, 0.5, 8),
	-- How far the camera stays off a wall it would otherwise go into.
	WallPadding = 0.5,

	-- First person: extra camera offset from the head (camera space). Nudge if the gun sits badly in view.
	FirstPersonOffset = Vector3.new(0, 0, 0),

	-- Switch between shoulder view and first person. Scrolling in/out also switches.
	ToggleKey = Enum.KeyCode.V,
	ToggleGamepadKey = Enum.KeyCode.ButtonR3,

	-- Look speed. Mouse is multiplied by the player's own Roblox sensitivity setting.
	MouseSensitivity = 0.25, -- degrees per pixel at sensitivity 1
	GamepadSpeed = 240, -- degrees per second at full stick
	GamepadDeadzone = 0.15,
	PitchLimit = 80, -- degrees up or down
})
