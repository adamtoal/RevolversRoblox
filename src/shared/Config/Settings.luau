--!strict
-- The Settings menu (Client/Controllers/SettingsController): what players can change, how far, and what it starts at.
-- SettingsService saves it. clean() decides what is valid, on both sides.

export type Value = number | boolean | string

-- Sliders: from Min to Max in Steps.
local RANGES: { [string]: { Min: number, Max: number, Step: number } } = {
	Sensitivity = { Min = 0.1, Max = 2, Step = 0.05 }, -- mouse, stick and finger; for the mouse also times Roblox's own setting
	CameraSide = { Min = 1, Max = 2, Step = 1 }, -- over the left or the right shoulder
	FieldOfView = { Min = 60, Max = 90, Step = 1 }, -- degrees, in both views
	Music = { Min = 0, Max = 1, Step = 0.05 },
	Effects = { Min = 0, Max = 1, Step = 0.05 }, -- 1 = as loud as the sounds were made
	Gunshots = { Min = 0, Max = 1, Step = 0.05 }, -- these two are part of Effects
	MenuSounds = { Min = 0, Max = 1, Step = 0.05 },
	Crosshair = { Min = 1, Max = 5, Step = 1 }, -- which of CrosshairColors
	CrosshairShape = { Min = 1, Max = 4, Step = 1 }, -- which of CrosshairShapes
	CrosshairSize = { Min = 4, Max = 20, Step = 1 }, -- pixels, like the next two
	CrosshairGap = { Min = 0, Max = 16, Step = 1 },
	CrosshairThickness = { Min = 1, Max = 6, Step = 1 },
	HudSize = { Min = 0.8, Max = 1.3, Step = 0.05 },
	EnemyColor = { Min = 1, Max = 4, Step = 1 }, -- which of EnemyColors
	TeamColor = { Min = 1, Max = 4, Step = 1 },
	Graphics = { Min = 1, Max = 3, Step = 1 }, -- which of Config/Graphics' levels
	PhoneGraphics = { Min = 1, Max = 3, Step = 1 },
}

local DEFAULTS: { [string]: Value } = {
	Sensitivity = 1,
	InvertY = false,
	CameraSide = 2,
	AutoJump = true,
	RollKey = "LeftControl",
	Graphics = 3, -- on computers and consoles
	PhoneGraphics = 1, -- on phones and tablets
	FieldOfView = 70,
	Crosshair = 1,
	CrosshairShape = 1,
	CrosshairSize = 8,
	CrosshairGap = 6,
	CrosshairThickness = 2,
	CrosshairOutline = true,
	HudSize = 1,
	ControlsList = true, -- the keys at the bottom left
	Medals = true,
	StreakPosters = true,
	EnemyColor = 1,
	TeamColor = 1,
	Names = true, -- above heads
	KillFeed = true,
	Trading = true, -- others may ask to trade
	Music = 0.6,
	MusicOn = true,
	Effects = 1,
	EffectsOn = true,
	Gunshots = 1,
	MenuSounds = 1,
}

-- Keys that can be the roll key: everything near the left hand that does nothing else (walking, jumping and the menus' keys are taken).
-- Name of the Enum.KeyCode = what the menu calls it. F inspects the gun. Controllers always roll with B.
local ROLL_KEYS: { [string]: string } = {
	LeftControl = "Left Ctrl", LeftShift = "Left Shift", LeftAlt = "Left Alt", CapsLock = "Caps Lock", MouseMiddleButton = "Middle mouse",
	Q = "Q", E = "E", R = "R", G = "G", T = "T", Z = "Z", X = "X", C = "C", B = "B",
}

local Settings = {
	Ranges = RANGES,
	Defaults = DEFAULTS,
	RollKeys = ROLL_KEYS,
	CrosshairColors = { "ffffff", "ffd23f", "6df06a", "4fd8ff", "ff6be0" }, -- the circles in the menu show the same ones
	CrosshairShapes = { "Cross", "Open", "Dot", "Circle" }, -- Ui/CrosshairShape draws them; the buttons in the menu say the same
	-- The outline round a player, and the softer colour of the name above them. Only colours: what you can see of an opponent never changes.
	EnemyColors = { { Line = "ff302a", Name = "ff8f76" }, { Line = "ff9a1f", Name = "ffb35c" }, { Line = "ffe23a", Name = "ffec85" }, { Line = "ff4fd0", Name = "ff93e1" } },
	TeamColors = { { Line = "4db0ff", Name = "7accff" }, { Line = "5fe36a", Name = "96f09d" }, { Line = "ffffff", Name = "ffffff" }, { Line = "b47cff", Name = "cfabff" } },
	SaveAfter = 1, -- seconds after the last change the client sends it
	SaveCooldown = 0.5, -- between one player's requests (server rate limit)
}

-- One valid setting, or nil: numbers land on a step inside their range.
function Settings.check(name: string, value: unknown): Value?
	local default = DEFAULTS[name]
	if default == nil or type(value) ~= type(default) then return nil end
	if name == "RollKey" then return if ROLL_KEYS[value :: string] then value :: string else nil end
	local range = RANGES[name]
	if range == nil then return value :: Value end
	local n = value :: number
	if n ~= n then return nil end
	n = math.clamp(n, range.Min, range.Max)
	return math.clamp(math.round(n / range.Step) * range.Step, range.Min, range.Max)
end

-- All settings, with the default for whatever is missing or wrong.
function Settings.clean(raw: unknown): { [string]: Value }
	local result = {}
	for name, default in DEFAULTS do
		local checked = if type(raw) == "table" then Settings.check(name, (raw :: any)[name]) else nil
		result[name] = if checked == nil then default else checked
	end
	return result
end

return Settings
