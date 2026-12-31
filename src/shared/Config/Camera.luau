--!strict
-- Camera and view tuning. Client-only visuals; nothing here affects hit checks.

return table.freeze({
	-- Third person: camera position relative to the head, in camera space (right, up). Distance back is the zoom.
	-- The mouse is free here: aim and shoot at the cursor. Hold right mouse to turn the camera.
	ShoulderOffset = Vector3.new(2, 0.5, 0),
	-- Scroll-wheel zoom distance, in studs. Scrolling in past ZoomMin switches to first person.
	ZoomDefault = 8,
	ZoomMin = 5,
	ZoomMax = 16,
	ZoomStep = 1.5,
	-- How far the camera stays off a wall it would otherwise go into.
	WallPadding = 0.5,
	-- How fast it glides in when something is in the way, and back out. Without it a post that passes behind you makes the picture jump.
	WallIn = 30,
	WallOut = 8,
	-- Your own body fades when a wall pushes the camera close to it: studs from the head where that starts and where it is gone.
	FadeFrom = 4,
	FadeTo = 2,

	-- First person (mouse locked, aim at screen centre): extra camera offset from the head (camera space).
	FirstPersonOffset = Vector3.new(0, 0, 0),
	-- How much of the arm's natural movement (walk bob, turning lag) shows in first person.
	-- 0 = gun frozen on screen, 1 = full movement.
	FirstPersonSway = 0.1,
	-- How quickly the gun settles back after moving. Higher = snappier.
	FirstPersonSwaySmoothing = 6,
	-- Where the gun sits in first person (camera space, studs: right, up, back) and how it is turned (degrees: up,
	-- towards you, rolled). The arm is drawn smaller, so the gun stands out, and runs from the hand towards the elbow.
	FirstPersonGun = Vector3.new(1.3, -0.88, -2.42),
	FirstPersonGunTurn = Vector3.new(4, 8, -2),
	FirstPersonArmScale = 0.74,
	FirstPersonElbow = Vector3.new(2.05, -1.45, -0.4),

	-- Switch between shoulder view and first person.
	ToggleKey = Enum.KeyCode.V,
	ToggleGamepadKey = Enum.KeyCode.ButtonR3,

	-- Look speed. Mouse is multiplied by the player's own Roblox sensitivity setting and the one in our Settings menu (Config/Settings, also the field of view).
	MouseSensitivity = 0.25, -- degrees per pixel at sensitivity 1
	GamepadSpeed = 240, -- degrees per second at full stick
	GamepadDeadzone = 0.15,
	PitchLimit = 80, -- degrees up or down

	-- Crosshair (pixels): four lines with a gap and a centre dot. Kick = how much the gap grows per shot.
	CrosshairGap = 6,
	CrosshairLineLength = 8,
	CrosshairThickness = 2,
	CrosshairKick = 6,
	CrosshairKickRecover = 0.25, -- seconds to shrink back
})
