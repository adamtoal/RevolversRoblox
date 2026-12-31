--!strict
-- Playing on a phone or tablet (Client/Controllers/TouchController, Client/Ui/AimAssist). The buttons themselves: StarterGui.TouchControls.

return table.freeze({
	LookSpeed = Vector2.new(0.42, 0.32), -- degrees per pixel a finger moves, times Sensitivity in Settings
	-- Pinching: the zoom follows the fingers. This much closer than the closest zoom goes into first person,
	-- and in first person bringing the fingers this much together goes out again.
	IntoFirst = 0.85,
	OutOfFirst = 0.85,

	-- Shooting: hold the button and look around, let go to fire. Let go this many seconds too early, and it fires as soon as the gun is ready.
	Early = 0.2,
	RollEarly = 0.3, -- the same for Roll: tapped just before the cooldown is over or before you land
	RollReach = 1.4, -- times the size of the Roll button: a finger that lands this close still rolls
	Press = 0.1, -- seconds a shot or roll counts as pressed: a few steps of the simulation

	PressedScale = 0.92, -- size of a button under a finger
	PressedTime = 0.08,

	-- Aim assist: only on touch, only near enemies in plain sight and while a finger is aiming. Never fires by itself.
	Assist = table.freeze({
		Range = 160, -- studs
		Body = 3, -- studs from an enemy, plus Around: that close to the crosshair it helps
		Around = 3, -- degrees
		-- These count in full right on an enemy and fade to nothing at the edge of that.
		Slow = 0.62, -- how fast you look
		Pull = 0.22, -- of a finger that moves towards an enemy: how much of it goes straight to them
		PullEase = 6, -- at most this share of the way to them a second, so it fades out near their middle
		Follow = 0.35, -- how much of an enemy's own movement the view goes along with
		EaseIn = 0.3, -- seconds until the help is there, and until it is gone
		EaseOut = 0.2,
		Glide = 0.15, -- seconds the view trails behind an enemy it goes along with
		BendBody = 1.4, -- studs from the middle of a body part, plus BendAround: a shot that close still goes to the enemy
		BendAround = 0.5, -- degrees
	}),
})
