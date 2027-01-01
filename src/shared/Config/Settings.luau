--!strict
-- The Settings menu (Client/Controllers/SettingsController): what players can change, how far, and what it starts at.
-- SettingsService saves it. clean() decides what is valid, on both sides.

export type Value = number | boolean | string

-- Sliders: from Min to Max in Steps.
local RANGES: { [string]: { Min: number, Max: number, Step: number } } = {
	Sensitivity = { Min = 0.1, Max = 2, Step = 0.05 }, -- times Camera.MouseSensitivity and Roblox's own setting
	FieldOfView = { Min = 60, Max = 90, Step = 1 }, -- degrees, in both views
	Music = { Min = 0, Max = 1, Step = 0.05 },
	Effects = { Min = 0, Max = 1, Step = 0.05 }, -- 1 = as loud as the sounds were made
	Crosshair = { Min = 1, Max = 5, Step = 1 }, -- which of CrosshairColors
	Graphics = { Min = 1, Max = 3, Step = 1 }, -- which of Config/Graphics' levels
	PhoneGraphics = { Min = 1, Max = 3, Step = 1 },
}

local DEFAULTS: { [string]: Value } = {
	Sensitivity = 1,
	RollKey = "LeftControl",
	Graphics = 3, -- on computers and consoles
	PhoneGraphics = 1, -- on phones and tablets
	FieldOfView = 70,
	Crosshair = 1,
	Names = true, -- above heads
	KillFeed = true,
	Trading = true, -- others may ask to trade
	Music = 0.6,
	MusicOn = true,
	Effects = 1,
	EffectsOn = true,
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
