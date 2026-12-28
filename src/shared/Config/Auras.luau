--!strict
-- Killstreak auras: a thin glowing edge round a player on a run of kills without dying, with a soft haze, faint wisps of fire and a few embers. Looks only.
-- Drawn by Client/Ui/Auras. No red: the dead glow red.

local rgb = Color3.fromRGB

export type Look = {
	Kills: number,
	Edge: Color3, EdgeTo: Color3, -- the edge breathes between these two
	Haze: Color3, HazeShow: number, -- how strongly the soft glow shows, 0 to 1
	FlameShow: number, -- how strongly the wisps of fire show, 0 to 1
	Embers: number, -- per second, over the whole body
}

return table.freeze({
	Glow = "rbxassetid://109209966016693", -- a soft round spot, used for haze and embers
	EdgeShow = NumberRange.new(0.7, 1), -- how strongly the edge shows as it breathes
	Breath = 2.4, -- seconds per breath
	HazeReach = 0.6, -- studs the haze is wider than the limb
	FlameRate = 10, -- wisps per second from every limb
	FlameRise = 4, -- studs per second per second
	HandSize = 0.4, -- first person: wisps and embers on the hand and gun, against those on a body
	HandHaze = 0.75, -- studs
	PopTime = 0.7, -- seconds of the flash when a level is reached
	PopFill = 0.35, -- how strongly the whole body lights up in that flash
	PopEmbers = 3, -- embers thrown off by every limb
	FadeIn = 0.35,
	FadeOut = 0.5,
	Far = 400, -- studs; no aura past this
	Levels = table.freeze({
		{ Kills = 5, Edge = rgb(255, 122, 24), EdgeTo = rgb(255, 176, 70), Haze = rgb(255, 120, 20), HazeShow = 0.07, FlameShow = 0.2, Embers = 0 },
		{ Kills = 10, Edge = rgb(168, 70, 255), EdgeTo = rgb(222, 150, 255), Haze = rgb(150, 50, 255), HazeShow = 0.09, FlameShow = 0.25, Embers = 5 },
		{ Kills = 15, Edge = rgb(40, 150, 255), EdgeTo = rgb(170, 235, 255), Haze = rgb(30, 140, 255), HazeShow = 0.12, FlameShow = 0.3, Embers = 9 },
		{ Kills = 20, Edge = rgb(255, 190, 20), EdgeTo = rgb(255, 246, 190), Haze = rgb(255, 180, 20), HazeShow = 0.16, FlameShow = 0.36, Embers = 15 },
	} :: { Look }),
})
