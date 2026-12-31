--!strict
-- The wanted poster that tells everyone in a match who is on a killstreak. Shown by Client/Controllers/StreakPosterController.
-- One look for each level of Config/Auras, in the same order.

local H = Color3.fromHex

local function shades(top: string, middle: string, bottom: string): ColorSequence
	local K = ColorSequenceKeypoint.new
	return ColorSequence.new({ K(0, H(top)), K(0.25, H(top)), K(0.58, H(middle)), K(0.85, H(bottom)), K(1, H(bottom)) })
end

return table.freeze({
	SlideIn = 0.5, -- seconds
	Stamp = 0.45, -- seconds from the start of the slide to the medal
	StampTime = 0.35,
	Hold = 3.9, -- seconds from the start of the slide to leaving
	SlideOut = 0.4,
	Gap = 0.25, -- seconds between two posters
	Tilt = -7, -- degrees it comes in with
	MostWaiting = 3, -- posters in line; more than that would be old news
	Levels = table.freeze({ -- Medal: Id in Config/Medals
		{ Medal = "Bloodthirsty", Colors = shades("ffe27a", "ff9a1f", "ff6a10") },
		{ Medal = "Unstoppable", Colors = shades("ffc4f2", "dc74ff", "a44bff") },
		{ Medal = "StoneCold", Colors = shades("b8ffe4", "4fe6d2", "35a8ff") },
		{ Medal = "LivingLegend", Colors = shades("fffbe0", "ffe26a", "ffc21a") },
	}),
	Teams = table.freeze({
		Cowboys = shades("ffc2ae", "ff7a5c", "f5452f"),
		Sheriffs = shades("d0f0ff", "6cccff", "349dfa"),
	}) :: { [string]: ColorSequence },
	NoTeam = shades("ffffff", "ffffff", "d9e2ec"), -- Free-for-All
})
