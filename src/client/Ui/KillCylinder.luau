--!strict
-- The cylinder under a kill (StarterGui.KillEffects.Words.Content.Wheel): every kill in a row loads a round, and every fifth
-- fills it, which is when the next killstreak aura is reached (Config/Auras). A full one turns that aura's colour, each in its own way:
-- orange spins once, purple whirls, ice blue stops dead and shatters, gold opens a star and fires all five.
--   KillCylinder.draw(wheel, kill, t) poses everything for a moment t of that kill; it keeps nothing in between.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Levels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Auras") :: ModuleScript).Levels

local KillCylinder = {}

export type Look = { deep: Color3, main: Color3, light: Color3 }

local FULL = 5 -- rounds in the cylinder
local NOTCH = 360 / FULL
local HIT = 0.52 -- seconds after the kill a full cylinder changes
local CHASE = 0.045 -- seconds between rounds changing colour
local FIRE_AT, FIRE_STEP, FIRE_TIME = 0.55, 0.07, 0.5 -- gold: seconds after the change
local STOP = 0.42 -- ice blue: seconds after the change it stops dead
local GROW = { 0.28, 0.34, 0.4, 0.36 } -- how much bigger a full one gets, by level
local SINK = 0.24 -- how far it moves down as it grows, to stay clear of the name
local STAR = 2.05 -- its width against the cylinder
local INK, WHITE = Color3.fromRGB(43, 18, 6), Color3.new(1, 1, 1)
local BRASS: Look = { deep = Color3.fromRGB(122, 74, 8), main = Color3.fromRGB(255, 201, 60), light = Color3.fromRGB(255, 244, 216) }

local looks: { [number]: Look } = { [0] = BRASS }
for i, level in Levels do
	looks[i] = { deep = level.Edge:Lerp(INK, 0.55), main = level.Edge, light = level.EdgeTo }
end

local function ramp(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

local function out(x: number): number
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- 0 to 1 with a small overshoot
local function snap(x: number): number
	x = math.clamp(x, 0, 1) - 1
	return 1 + 2.7 * x ^ 3 + 1.7 * x ^ 2
end

-- Always the same "random" number for the same i
local function pick(i: number): number
	local s = math.sin(i * 127.1 + 11.7) * 43758.5453
	return s - math.floor(s)
end

-- Which round this kill loads, if that fills the cylinder, and the level before and after it.
function KillCylinder.read(kill: number): (number, boolean, number, number)
	local slot = (kill - 1) % FULL + 1
	return slot, slot == FULL, math.min((kill - 1) // FULL, #Levels), math.min(kill // FULL, #Levels)
end

-- The colours of the moment, for everything else on screen.
function KillCylinder.look(kill: number, t: number): (Look, number)
	local _, full, from, to = KillCylinder.read(kill)
	local level = if full and t >= HIT then to else from
	return looks[level], level
end

-- Seconds the words stay
function KillCylinder.hold(kill: number): number
	local _, full, _, to = KillCylinder.read(kill)
	return if full then 1.25 + 0.18 * to else 0.95
end

local function turned(kill: number, t: number): number
	local slot, full, _, to = KillCylinder.read(kill)
	local degrees = -NOTCH * (slot - 1) - NOTCH * snap((t - 0.3) / 0.18)
	local u = t - HIT
	if not full or u < 0 then return degrees end
	if to == 1 then return degrees - 360 * out(u / 0.75) end
	if to == 2 then return degrees - 1080 * out(u) end
	if to == 3 then
		local rattle = if u > STOP then 6 * math.sin((u - STOP) * 60) * math.exp(-(u - STOP) * 14) else 0
		return degrees - 1440 * smooth(u / STOP) - rattle
	end
	return degrees - 720 * smooth(u / 0.55)
end

local function around(thing: any, angle: number, distance: number)
	thing.Position = UDim2.fromScale(0.5 + math.sin(angle) * distance, 0.5 - math.cos(angle) * distance)
	thing.Rotation = math.deg(angle)
end

local restSize: UDim2?, restPosition: UDim2?

function KillCylinder.draw(wheel: any, kill: number, t: number)
	local slot, full, from, to = KillCylinder.read(kill)
	local look, level = KillCylinder.look(kill, t)
	local u = t - HIT -- time since a full one changed
	local hit = full and u >= 0
	local flash = if hit then math.exp(-u * 7) else 0
	local hold = KillCylinder.hold(kill)

	local size, position = restSize or wheel.Size, restPosition or wheel.Position
	restSize, restPosition = size, position
	local grow = 1 + (if full then GROW[to] * snap(u / 0.2) * (if u > 0 then 1 else 0) * (1 - 0.25 * ramp(t, hold - 0.15, hold + 0.2)) elseif from > 0 then 0.1 else 0)
	wheel.Size = UDim2.fromScale(size.X.Scale * grow, size.Y.Scale * grow)
	wheel.Position = UDim2.fromScale(position.X.Scale, position.Y.Scale + (grow - 1) * SINK * size.Y.Scale)

	-- The cylinder and its rounds
	local cylinder, rotation = wheel.Cylinder, turned(kill, t)
	cylinder.Rotation = rotation
	cylinder.BackgroundColor3 = if level > 0 then INK:Lerp(look.deep, 0.5) else INK
	cylinder.BackgroundTransparency = if level == #Levels then 0.04 else 0.2 -- the star must not shine through
	cylinder.UIStroke.Color = look.light:Lerp(WHITE, flash)
	cylinder.UIStroke.Thickness = if level > 0 then 0.055 else 0.045
	cylinder.Hub.BackgroundColor3 = look.light
	local drop = ramp(t, 0.16, 0.29)
	for i = 1, FULL do
		local chamber = cylinder["Chamber" .. i]
		local round = chamber.Round
		chamber.UIStroke.Color = look.light
		round.Visible = i <= slot
		if i > slot then continue end
		local since = u - (slot - i) * CHASE -- the newest changes first
		local changed = full and since >= 0
		local color = looks[if changed then to else from]
		local lit = if changed then math.exp(-since * 6) else 0
		local s = if i == slot then 2.3 - 1.22 * drop else 1.08
		round.Size, round.BackgroundTransparency = UDim2.fromScale(s, s), if i == slot then 1 - drop else 0
		round.BackgroundColor3, round.UIStroke.Color = color.main:Lerp(WHITE, lit), color.deep
		round.UIStroke.Transparency = if i == slot then 1 - 0.7 * drop else 0.3
		round.Primer.BackgroundColor3, round.Primer.BackgroundTransparency = color.deep, if i == slot then 1 - 0.6 * drop else 0.4
	end

	-- Haze and faint fire, like the aura
	wheel.Haze.Visible = level > 0
	wheel.Haze.ImageColor3, wheel.Haze.ImageTransparency = look.main, 0.6 - 0.4 * flash
	for i, wisp in wheel.Wisps:GetChildren() do
		wisp.Visible = i <= (if level > 0 then 12 + 3 * level else 0)
		if not wisp.Visible then continue end
		local life = 0.6 + pick(i) * 0.4
		local v = (t + pick(i + 40) * life) % life / life
		local angle = pick(i + 80) * math.pi * 2
		wisp.Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.475, 0.5 - math.cos(angle) * 0.275 - v * v * 0.75)
		wisp.Size = UDim2.fromScale(0.3 * (1 - v), (0.55 + 0.4 * v) * (1 - 0.5 * v))
		wisp.ImageColor3 = if i % 3 == 0 then look.light else look.main
		wisp.ImageTransparency = 1 - (0.6 + 0.08 * level) * math.sin(v * math.pi)
	end

	-- What each full one adds
	local rings = if to == 1 then 1 elseif to == 2 then 3 else 2
	for i = 1, 3 do
		local ring = wheel.Rings["Ring" .. i]
		local v = u / 0.55 - (i - 1) * 0.18
		if to == 3 and i == 3 then v = (u - STOP) / 0.4 end -- ice blue: one more as it stops
		ring.Visible = hit and v > 0 and v < 1 and (i <= rings or to == 3)
		if not ring.Visible then continue end
		local s = 1.1 + out(v) * (1.3 + 0.2 * to)
		ring.Size = UDim2.fromScale(s, s)
		ring.UIStroke.Color, ring.UIStroke.Transparency, ring.UIStroke.Thickness = look.light, 1 - (1 - out(v)) * 0.9, (0.065 * (1 - out(v)) + 0.006) / s
	end

	local shatter = u - STOP
	for i, shard in wheel.Shards:GetChildren() do
		shard.Visible = hit and to == 3 and shatter > 0 and shatter < 0.7
		if not shard.Visible then continue end
		around(shard, i * math.pi * 2 / 14 + pick(i) * 0.3, 0.6 + out(shatter / 0.5) * (0.55 + pick(i + 9) * 0.45))
		local s = 0.42 * (1 - shatter / 0.7) * (1 + pick(i + 3))
		shard.Size = UDim2.fromScale(s * 0.55, s * 1.25)
	end

	wheel.Spin.Visible = hit and to == 2 and u < 1
	if wheel.Spin.Visible then
		wheel.Spin.Rotation = rotation
		for i = 1, 2 do wheel.Spin["Arc" .. i].UIStroke.Transparency = u end
	end

	local golden = level == #Levels
	local open = if hit then snap(u / 0.25) else 1
	wheel.Star.Visible = golden
	wheel.Star.Size, wheel.Star.Rotation = UDim2.fromScale(1 + (STAR - 1) * open, 1 + (STAR - 1) * open), rotation
	local shine = if hit and golden then 0.3 * snap(u / 0.3) * (1 - ramp(t, hold - 0.3, hold + 0.1)) else 0
	for i, ray in wheel.Rays:GetChildren() do
		ray.Visible = shine > 0
		if shine <= 0 then continue end
		around(ray, i * math.pi / 6 + t * 0.35, 0.95)
		ray.BackgroundTransparency = 1 - shine
	end
	for i = 1, FULL do
		local bolt = wheel.Bolts["Bolt" .. i]
		local v = (u - FIRE_AT - (i - 1) * FIRE_STEP) / FIRE_TIME
		bolt.Visible = hit and golden and v > 0 and v < 1
		if not bolt.Visible then continue end
		local length = 0.75 * (1 - v) + 0.1
		around(bolt, math.rad(rotation + (i - 1) * NOTCH), 0.5 + out(v) * 1.8 - length / 2)
		bolt.Size, bolt.BackgroundTransparency = UDim2.fromScale(0.13 * (1 - 0.5 * v), length), v
	end

	wheel.Flash.Visible = flash > 0.02
	wheel.Flash.ImageColor3, wheel.Flash.ImageTransparency = look.light, 1 - 0.75 * flash
end

return KillCylinder
