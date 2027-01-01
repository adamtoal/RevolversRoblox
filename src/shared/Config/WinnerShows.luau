--!strict
-- What the winners do on the winner screen (user's picks, 2026-12-31). They take turns: the server counts (Round attribute Show).
-- Steps: { start, how long, ease, what it ends at }. Angles in degrees (see Ui/WinnerRig), distances in studs.
--   RS RE RH: right shoulder, elbow, wrist; LS LE LH: the left ones; N neck; B upper body; RL LL: hips
--   Yaw, Squat, Up: the whole character; Spin: the gun round the finger; Aim: 1 = the barrel points at the target
-- Made in Blender first: Assets/winner_shows.py. Positions: P(right, away from the camera, up from the middle of a character).

local function V(x: number, y: number, z: number): Vector3 return Vector3.new(x, y, z) end
local function P(right: number, away: number, up: number): Vector3 return Vector3.new(-right, up, away) end

local ZERO = Vector3.zero
local READY = { RS = V(-28, 6, 0), RE = V(-78, 0, 0) } -- gun in front of the belly
local UP = { RS = V(8, 12, 0), RE = V(-150, 0, 0) } -- muzzle beside the head
local AIM = { Aim = 1, RS = V(-80, 0, 0), RE = ZERO }
local AKIMBO = { LS = V(6, -34, 0), LE = V(-72, 34, 0) } -- left hand on the hip
local WIDE = { B = V(0, 0, 14), N = V(0, 0, -12), RL = V(12, 4, 0), LL = V(-12, -4, 0) } -- one foot forward
local TIP_HAT = { LS = V(-150, -14, 0), LE = V(-66, 24, 0) }
local DOWN = { RS = V(12, 8, 0), RE = V(-34, 0, 0) }

local function mix(...: { [string]: any }): { [string]: any }
	local all = {}
	for _, part in { ... } do
		for key, value in part do all[key] = value end
	end
	return all
end

local WinnerShows = {}

WinnerShows.Order = { "Glass", "Hat", "Tricks" }
WinnerShows.Corner = { Hat = true, Tricks = true } -- the title makes room for what flies through the air

WinnerShows.Glass = {
	Fire = { { 0.8, 1 }, { 1.1, 1 }, { 1.4, 1 }, { 1.65, 2 }, { 1.85, 3 }, { 2.2, 1 }, { 2.2, 2 }, { 2.2, 3 }, { 2.2, 4 } }, -- time, who
	Holes = { Vector2.new(700, 215), Vector2.new(330, 455), Vector2.new(770, 520), Vector2.new(235, 250), Vector2.new(905, 330) }, -- of a 1600 x 732 picture
	Smash = 2.25,
	Smoke = { 2.6, 3 }, -- it comes out of the winner's barrel,
	Blow = 3.05, -- and is blown away
	Target = { P(2.5, -10.2, -0.9), P(2, -10.2, -0.9), P(3.4, -10.2, -0.9), P(1.6, -10.2, -0.9) }, -- just under the lens
	Moves = {
		{
			{ 0.02, 0.18, "io", READY }, { 0.06, 0.44, "lin", { Spin = 720 } }, { 0.48, 0.22, "back", AIM }, { 0.5, 0.25, "io", mix(WIDE, { LS = V(18, -14, 0) }) },
			{ 2.48, 0.34, "io", { Aim = 0, RS = V(-34, -14, 0), RE = V(-128, 0, 0), B = V(0, 0, 6), N = V(10, 0, 14) } }, { 2.95, 0.2, "io", { N = V(17, 0, 17), B = V(5, 0, 8) } },
			{ 3.45, 0.25, "io", { N = ZERO, B = ZERO } }, { 3.45, 0.2, "io", READY }, { 3.5, 0.62, "out", { Spin = 1800 } }, { 4, 0.3, "io", DOWN },
			{ 3.85, 0.3, "io", TIP_HAT }, { 4.2, 0.16, "io", { N = V(16, 0, 0) } }, { 4.45, 0.2, "io", { N = ZERO } },
		},
		{
			{ 0.15, 0.3, "io", { N = V(0, 0, 14) } }, { 1.25, 0.26, "back", mix(AIM, WIDE, { N = ZERO }) },
			{ 2.65, 0.35, "io", mix(UP, { Aim = 0, B = ZERO }) }, { 3, 0.3, "io", AKIMBO }, { 3.3, 0.4, "io", { N = V(0, 0, 16) } },
		},
		{
			{ 0.2, 0.3, "io", { N = V(0, 0, -14) } }, { 1.45, 0.26, "back", mix(AIM, WIDE, { N = ZERO }) },
			{ 2.65, 0.3, "io", { Aim = 0, RS = V(-168, 8, 0), RE = V(-8, 0, 0), LS = V(-160, -14, 0), LE = V(-16, 0, 0), B = ZERO, RL = V(0, 3, 0), LL = V(0, -3, 0) } },
			{ 2.9, 0.14, "io", { Squat = 30 } }, { 3.04, 0.2, "out", { Squat = 0, Up = 1.1 } }, { 3.24, 0.19, "inn", { Up = 0 } }, { 3.43, 0.09, "out", { Squat = 26 } }, { 3.52, 0.14, "io", { Squat = 0 } },
			{ 3.66, 0.18, "out", { Up = 0.8 } }, { 3.84, 0.17, "inn", { Up = 0 } }, { 4.01, 0.08, "out", { Squat = 22 } }, { 4.09, 0.18, "io", { Squat = 0 } },
			{ 4.15, 0.3, "io", { LS = V(4, -10, 0), LE = V(-20, 0, 0), RS = V(-150, 14, 0) } },
		},
		{
			{ 0.3, 0.3, "io", { N = V(0, 0, -20) } }, { 1.7, 0.28, "back", mix(AIM, WIDE, { N = ZERO }) },
			{ 2.7, 0.35, "io", mix(READY, { Aim = 0, B = ZERO }) }, { 2.8, 0.7, "lin", { Spin = 720 } }, { 3.5, 0.3, "io", mix(UP, { N = V(0, 0, -14) }) },
		},
	},
}

WinnerShows.Hat = {
	Fire = { { 1.62, 1 }, { 2.2, 2 }, { 2.78, 3 } },
	-- The winner's hat: taken off, let go of, hit by each shot, and back on the head.
	Grab = 0.5, Let = 1.02, Land = 4,
	Ways = { { 1.62, P(0.5, -0.2, 6.1) }, { 2.2, P(-1, 0.2, 6.5) }, { 2.78, P(1.1, 0.2, 6.7) } },
	Tumble = { 0, 200, 560, 930, 1440 }, -- degrees turned, at each of those
	Gravity = 15,
	Moves = {
		{
			{ 0.16, 0.32, "io", { LS = V(-150, -8, 0), LE = V(-74, 26, 0) } }, { 0.5, 0.24, "io", { LS = V(-120, -6, 0), LE = V(-60, 10, 0), Squat = 22 } }, { 0.76, 0.22, "out", { LS = V(-172, -8, 0), LE = ZERO, Squat = 0 } },
			{ 1, 0.3, "io", { N = V(-34, 0, 0) } }, { 1.05, 0.32, "io", { Aim = 1, RS = V(-140, 0, 0), RE = ZERO } }, { 1.1, 0.35, "io", { LS = V(8, -24, 0), LE = V(-20, 0, 0) } },
			{ 1.95, 0.35, "io", mix(READY, { Aim = 0 }) }, { 2, 0.3, "io", { LS = V(10, 0, 0), LE = V(-30, 0, 0) } }, { 2.15, 1.2, "lin", { Spin = 1440 } }, { 3.1, 0.4, "io", { N = V(-20, 0, 0) } }, { 3.35, 0.3, "io", DOWN },
			{ 3.6, 0.3, "io", AKIMBO }, { 3.75, 0.2, "io", { N = ZERO } }, { 4, 0.07, "out", { Squat = 16 } }, { 4.1, 0.2, "io", { Squat = 0 } },
			{ 4.45, 0.32, "io", TIP_HAT }, { 4.85, 0.2, "io", { N = V(20, 0, 6) } }, { 5.2, 0.25, "io", { N = ZERO } }, { 5.3, 0.35, "io", AKIMBO },
		},
		{
			{ 1, 0.3, "io", { N = V(-22, 0, 24) } }, { 1.65, 0.3, "io", { Aim = 1, RS = V(-130, 0, 0), RE = ZERO } }, { 2.6, 0.3, "io", mix(UP, { Aim = 0 }) }, { 3.6, 0.3, "io", { N = V(0, 0, 26) } },
			{ 4.1, 0.22, "back", { RS = V(-168, 8, 0), RE = V(-6, 0, 0), LS = V(-150, -20, 0) } }, { 4.15, 0.1, "io", { Squat = 26 } }, { 4.25, 0.18, "out", { Squat = 0, Up = 0.9 } }, { 4.43, 0.17, "inn", { Up = 0 } },
			{ 4.6, 0.08, "io", { Squat = 20 } }, { 4.68, 0.15, "io", { Squat = 0 } }, { 5, 0.35, "io", mix(UP, { LS = V(4, -10, 0) }) },
		},
		{
			{ 1, 0.3, "io", { N = V(-22, 0, -24) } }, { 2.25, 0.3, "io", { Aim = 1, RS = V(-130, 0, 0), RE = ZERO } }, { 3.15, 0.3, "io", { Aim = 0, RS = V(4, 10, 0), RE = V(-40, 0, 0) } }, { 3.6, 0.3, "io", { N = V(0, 0, -26) } },
			{ 4.12, 0.2, "back", { LS = V(-160, -12, 0), LE = V(-16, 0, 0) } }, { 4.32, 0.16, "io", { LS = V(-160, -34, 0) } }, { 4.48, 0.16, "io", { LS = V(-160, -6, 0) } }, { 4.64, 0.16, "io", { LS = V(-160, -34, 0) } },
			{ 4.8, 0.16, "io", { LS = V(-160, -6, 0) } }, { 5, 0.35, "io", { LS = V(4, -10, 0) } },
		},
		{
			{ 1.05, 0.3, "io", { N = V(-22, 0, -30) } }, { 1.2, 0.3, "io", AKIMBO }, { 3.6, 0.3, "io", { N = V(0, 0, -30) } },
			{ 4.15, 0.22, "back", { RS = V(-168, 8, 0), RE = V(-6, 0, 0) } }, { 4.6, 0.16, "io", { RS = V(-150, 24, 0) } }, { 4.76, 0.16, "io", { RS = V(-168, 4, 0) } }, { 5.1, 0.35, "io", UP },
		},
	},
}

local ENDS = {
	mix(AIM, WIDE, AKIMBO),
	mix(UP, AKIMBO, { Yaw = 360 - 52, N = V(0, 0, 44) }),
	{ RS = V(6, 34, 0), RE = V(-72, -34, 0), Yaw = 360 + 48, N = V(0, 0, -40), LS = V(4, -8, 0) },
	mix(UP, { Yaw = 360 + 30, N = V(0, 0, -24), LS = V(4, -10, 0) }),
}
WinnerShows.Tricks = {
	Fire = {} :: { { number } },
	Toss = {} :: { { number } }, -- who: thrown, caught, how high, flips
	Target = { P(2.5, -10.2, -0.9), P(2, -10.2, -0.9), P(3.4, -10.2, -0.9), P(1.6, -10.2, -0.9) },
	Rain = 4.1, -- stars come down from here on
	Moves = {} :: { any },
}
for who = 1, 4 do
	local d = 0.12 * (who - 1) -- one after the other
	local first = 3.45 + 0.13 * (who - 1)
	table.insert(WinnerShows.Tricks.Fire, { first, who })
	table.insert(WinnerShows.Tricks.Fire, { first + 0.5, who })
	WinnerShows.Tricks.Toss[who] = { 1.42 + d, 2.42 + d, 2.9, 3 }
	WinnerShows.Tricks.Moves[who] = {
		{ 0.12 + d, 0.22, "io", READY }, { 0.18 + d, 1, "lin", { Spin = 1440 } }, { 1.2 + d, 0.16, "io", { Squat = 26, RS = V(-10, 6, 0), RE = V(-50, 0, 0) } }, { 1.36 + d, 0.16, "out", { Squat = 0, RS = V(-120, 6, 0), RE = V(-20, 0, 0) } },
		{ 1.5 + d, 0.14, "io", { N = V(-20, 0, 0) } }, { 1.6 + d, 0.6, "io", { Yaw = 360, RS = V(-20, 16, 0), RE = V(-40, 0, 0), LS = V(-20, -40, 0) } }, { 1.7 + d, 0.2, "io", { N = ZERO } },
		{ 2.2 + d, 0.18, "io", { RS = V(-70, 6, 0), RE = V(-46, 0, 0), N = V(-12, 0, 0), LS = V(4, -12, 0) } }, { 2.43 + d, 0.1, "out", { Squat = 18, RS = V(-34, 6, 0), RE = V(-60, 0, 0), N = ZERO } }, { 2.55 + d, 0.2, "io", { Squat = 0 } },
		{ 2.62 + d, 0.6, "out", { Spin = 2520 } }, { 3.05 + d, 0.24, "back", { RS = V(-172, 6, 0), RE = V(-4, 0, 0), LS = V(8, -20, 0) } }, { 4.5, 0.34, "back", ENDS[who] },
	}
end

return WinnerShows
