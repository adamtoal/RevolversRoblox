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
	-- Clear mountain morning, fresher than Outpost, no shadows either.
	TimberFalls = {
		Lighting = {
			ClockTime = 14.2,
			GeographicLatitude = 28,
			Brightness = 2.3,
			Ambient = rgb(160, 160, 164),
			OutdoorAmbient = rgb(176, 180, 188),
			ColorShift_Top = rgb(56, 40, 12),
			EnvironmentDiffuseScale = 0.3,
			EnvironmentSpecularScale = 0.15,
			ExposureCompensation = 0.1,
			GlobalShadows = false,
		},
		Atmosphere = { Density = 0.3, Offset = 0, Color = rgb(214, 234, 246), Decay = rgb(196, 222, 238), Glare = 0.1, Haze = 1.3 },
		Bloom = { Intensity = 0.3, Size = 30, Threshold = 1.8 },
		ColorCorrection = { Brightness = 0.01, Contrast = 0.06, Saturation = 0.08, TintColor = rgb(255, 252, 244) },
		SunRays = { Intensity = 0.04, Spread = 0.4 },
		Clouds = { Cover = 0.5, Density = 0.35, Color = rgb(255, 255, 255) },
	},
	-- Crisp winter day: cooler and a little darker than the others, or the snow glares. No shadows.
	TradingPost = {
		Lighting = {
			ClockTime = 14.2,
			GeographicLatitude = 28,
			Brightness = 1.7,
			Ambient = rgb(150, 154, 166),
			OutdoorAmbient = rgb(160, 168, 184),
			ColorShift_Top = rgb(40, 30, 12),
			EnvironmentDiffuseScale = 0.3,
			EnvironmentSpecularScale = 0.15,
			ExposureCompensation = 0.05,
			GlobalShadows = false,
		},
		Atmosphere = { Density = 0.3, Offset = 0, Color = rgb(214, 230, 246), Decay = rgb(200, 220, 240), Glare = 0, Haze = 1.4 },
		Bloom = { Intensity = 0.25, Size = 24, Threshold = 2 },
		ColorCorrection = { Brightness = 0, Contrast = 0.08, Saturation = 0.1, TintColor = rgb(250, 252, 255) },
		SunRays = { Intensity = 0.02, Spread = 0.4 },
		Clouds = { Cover = 0.55, Density = 0.3, Color = rgb(255, 255, 255) },
	},
} :: { [string]: Look }
