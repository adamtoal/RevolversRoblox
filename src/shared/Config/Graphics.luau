--!strict
-- The Graphics setting: what each level draws. Roblox's own graphics slider can't be reached from a game; this comes on top of it.
-- Nothing in here may change what a player can see of an opponent: outlines, shots and the map itself are the same on every level.
-- Bloom stays on everywhere: without ours Roblox adds its own, which glows more.

export type Level = {
	Name: string,
	Shadows: boolean, -- only the saloon has any: three quarters of all it draws
	SunRays: boolean,
	Clouds: boolean,
	Scenery: boolean, -- snow, chimney smoke, dust: particle emitters with the tag Scenery
	AuraFire: boolean, -- haze and flames of a killstreak aura; its outline and embers always show
}

local LEVELS: { Level } = {
	{ Name = "Low", Shadows = false, SunRays = false, Clouds = false, Scenery = false, AuraFire = false },
	{ Name = "Medium", Shadows = false, SunRays = false, Clouds = true, Scenery = true, AuraFire = true },
	{ Name = "High", Shadows = true, SunRays = true, Clouds = true, Scenery = true, AuraFire = true },
}

return { Levels = LEVELS }
