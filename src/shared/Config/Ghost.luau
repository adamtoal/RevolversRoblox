--!strict
-- Spawn protection's look (user, 2026-12-31): you are a ghost, see-through with mist at the boots, and turn solid from the boots up.
-- You are solid at the very moment you can be hit. Looks only: how long it lasts is Match.SpawnProtection. Drawn by Client/Controllers/GhostController.

return table.freeze({
	Color = Color3.fromRGB(176, 246, 238), -- the pale tint, haze and mist
	Edge = Color3.fromRGB(226, 255, 251), -- the line round the body, and the light that runs up
	Clear = 0.42, -- how see-through the body is
	ClearFeet = 0.82, -- and at the boots
	Tint = 0.32, -- how strongly the body is tinted, 0 to 1
	EdgeShow = 0.75,
	HandClear = 0.45, -- first person: your hand and gun
	FadeIn = 0.25, -- seconds to become a ghost
	Solid = 0.6, -- the last seconds of the protection, in which you turn solid
	Snap = 0.22, -- seconds it takes when a shot ends it early
	Soft = 0.16, -- how gradually a part turns solid as the light passes, as a share of your height
	Light = 1.8, -- studs, how thick the light that runs up is
	HazeShow = 0.13,
	HazeReach = 0.8, -- studs the haze is wider than the limb
	MistRate = 45, -- puffs per second at the boots
	MistShow = 0.2,
	Far = 400, -- studs; no mist past this
})
