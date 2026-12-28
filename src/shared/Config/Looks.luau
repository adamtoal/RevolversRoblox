--!strict
-- How each map is lit, by map name. Client only: LightingController puts a look on while the camera is on that map.
-- Everywhere else (saloon, menus) the place's own Lighting settings apply; a map without a look uses those too.

type Look = { [string]: { [string]: any } } -- Lighting, or the name of an effect in Lighting; Clouds sit in Terrain

local rgb = Color3.fromRGB

return {
	-- Golden afternoon, no shadows (user pick).
	Outpost = {
		Lighting = {
			ClockTime = 14.6,
			GeographicLatitude = 28,
			Brightness = 2.35,
			Ambient = rgb(172, 154, 152),
			OutdoorAmbient = rgb(184, 170, 178),
			ColorShift_Top = rgb(70, 40, 6),
			EnvironmentDiffuseScale = 0.3,
			EnvironmentSpecularScale = 0.15,
			ExposureCompensation = 0.1,
			GlobalShadows = false,
		},
		Atmosphere = { Density = 0.36, Offset = 0, Color = rgb(255, 232, 200), Decay = rgb(250, 222, 182), Glare = 0.2, Haze = 1.7 },
		Bloom = { Intensity = 0.35, Size = 30, Threshold = 1.8 },
		ColorCorrection = { Brightness = 0.01, Contrast = 0.06, Saturation = 0.08, TintColor = rgb(255, 246, 232) },
		SunRays = { Intensity = 0.05, Spread = 0.4 },
		Clouds = { Cover = 0.52, Density = 0.35, Color = rgb(255, 240, 220) },
	},
} :: { [string]: Look }
