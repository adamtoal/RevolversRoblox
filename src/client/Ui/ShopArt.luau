--!strict
-- Everything that moves in the shop's cards: the scenery behind the items and what each case does.
-- ShopController calls step() for the cards on screen. Sizes are in pixels of a 1600 x 900 screen.

local RunService = game:GetService("RunService")

local ShopArt = {}

local random = Random.new()
local H = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)
local sprites = "" -- a sheet of 4 x 3 pictures
local swirl = ""
local threads: { thread } = {} -- shows that are playing

local GLOW, STAR, BIRD, TUMBLEWEED, FLASH, HOLE, SHARD, BEAM = Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(2, 0), Vector2.new(3, 0), Vector2.new(0, 2), Vector2.new(1, 2), Vector2.new(2, 2), Vector2.new(3, 2)

local function rnd(a: number, b: number): number return random:NextNumber(a, b) end
local function smooth(u: number): number return u * u * (3 - 2 * u) end
local function clamp01(u: number): number return math.clamp(u, 0, 1) end

local function sprite(parent: Instance, cell: Vector2, color: Color3): ImageLabel
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency, image.Image, image.ImageColor3 = 1, sprites, color
	image.ImageRectSize, image.ImageRectOffset = Vector2.new(256, 256), cell * 256
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Parent = parent
	return image
end

local function dot(parent: Instance, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3, frame.BorderSizePixel, frame.AnchorPoint = color, 0, Vector2.new(0.5, 0.5)
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(0.5, 0), frame
	frame.Parent = parent
	return frame
end

---------------------------------------------------------------- scenery

-- vx, vy: speed. s: size. n: how many on a big card.
local FX: { [string]: any } = {
	ember = { n = 26, c = { H("ffd257"), H("ff8a2a"), H("ff5a1a") }, vx = { -18, 18 }, vy = { -120, -40 }, s = { 3, 7 } },
	snow = { n = 34, c = { WHITE }, vx = { -22, 10 }, vy = { 30, 80 }, s = { 3, 7 } },
	sparkle = { n = 18, c = { WHITE, H("ffe6ff"), H("fff3b0") }, vx = { -6, 6 }, vy = { -18, -5 }, s = { 14, 32 } },
	dust = { n = 20, c = { H("fff2cc"), H("ffe0a0") }, vx = { 30, 95 }, vy = { -14, 6 }, s = { 2, 5 } },
	card = { n = 11, c = { WHITE }, vx = { -14, 14 }, vy = { 40, 85 }, s = { 30, 46 } },
	confetti = { n = 24, c = { H("f2b824"), H("2fa7a0"), H("e2452f"), H("f07fb0") }, vx = { -16, 16 }, vy = { 26, 70 }, s = { 4, 8 } },
	gold = { like = "sparkle", n = 20, c = { H("ffd257"), H("fff3b0"), H("ffb52a") }, vx = { -4, 4 }, vy = { 4, 16 }, s = { 12, 28 } },
	mist = { like = "fog", n = 8, c = { H("8fe8c8") }, vx = { 14, 34 }, vy = { -3, 3 }, s = { 150, 260 } },
	spores = { like = "ember", n = 16, c = { H("8dff4a"), H("d9ff7a") }, vx = { -12, 12 }, vy = { -34, -10 }, s = { 3, 6 } },
	fog = { n = 7, c = { H("b9b4ff") }, vx = { 14, 34 }, vy = { -3, 3 }, s = { 150, 260 } },
}

type Scene = { theme: string, w: number, h: number, back: any, front: any, land: any, halo: any, bits: { any }, move: { any }, fx: string }

local function at(scene: Scene, object: GuiObject, x: number, y: number, wide: number, tall: number)
	object.Position, object.Size = UDim2.fromScale(x / scene.w, y / scene.h), UDim2.fromScale(wide / scene.w, tall / scene.h)
end

local coinImage = ""

local function hoppers(s: Scene, n: number)
	for i = 1, n do
		s.move[i] = sprite(s.front, GLOW, WHITE)
		s.move[i].Image, s.move[i].ImageRectSize, s.move[i].ImageRectOffset = coinImage, Vector2.zero, Vector2.zero
	end
end

-- y: how high on the card the pile's top is. wide: how far from the middle they jump out.
local function hop(s: Scene, t: number, y: number, wide: number)
	for i, coin in ipairs(s.move) do
		local beat = t * 0.55 + i * 0.618
		local u, round = beat % 1 / 0.62, beat // 1 -- up and down, then a short rest
		coin.Visible = u < 1
		if u >= 1 then continue end
		local from = ((round * 0.618 + i * 0.37) % 1 - 0.5) * wide
		local spin, size = math.abs(math.cos(t * 6 + i)), 40 + i % 3 * 5
		at(s, coin, s.w * (0.5 + from + from * 0.7 * u), s.h * (y - (0.13 + 0.03 * (i % 3)) * 4 * u * (1 - u)), size * math.max(spin, 0.12), size)
		coin.ImageTransparency = math.clamp((math.abs(u - 0.5) - 0.42) / 0.08, 0, 1) -- comes out of the pile, not out of thin air
	end
end

local function flicker(s: Scene, light: any, t: number, x: number, y: number, size: number)
	at(s, light, s.w * x, s.h * y, size, size)
	light.ImageTransparency = 0.5 + 0.12 * math.sin(t * 7 + x * 9) + 0.07 * math.sin(t * 11.3)
end

local PRISM = { "ff7ae0", "6adcff", "ffe06a", "b08aff", "8affc8" }

-- The big movers of each theme: made once, then placed every frame.
local BUILD: { [string]: (Scene) -> () } = {
	Hellfire = function(s)
		for i = 1, 3 do
			local tail = Instance.new("Frame")
			tail.BorderSizePixel, tail.AnchorPoint, tail.BackgroundColor3, tail.Rotation = 0, Vector2.new(0.5, 0.5), WHITE, -51.5
			local gradient = Instance.new("UIGradient")
			gradient.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, H("fff0a0")), ColorSequenceKeypoint.new(0.2, H("ff9a30")), ColorSequenceKeypoint.new(1, H("ff4a10")) })
			gradient.Transparency = NumberSequence.new(0, 1)
			gradient.Parent, tail.Parent = tail, s.back
			s.move[i] = { tail = tail, head = dot(s.back, H("fff3b8")) }
		end
		s.move.heat = sprite(s.front, GLOW, H("ff6e14"))
	end,
	Mirage = function(s) for i, color in { "7affe8", "fff0a0", "ff9ae8" } do s.move[i] = sprite(s.back, GLOW, H(color)) end end,
	Mythic = function(s) -- light turning behind the case
		for i = 1, 10 do
			s.move[i] = sprite(s.back, BEAM, H(PRISM[i % #PRISM + 1]))
			s.move[i].ImageTransparency = 0.55
		end
	end,
	VIP = function(s) -- faint light turning behind the badge, over the wall
		for i = 1, 10 do
			s.move[i] = sprite(s.front, BEAM, H("ffe2a0"))
			s.move[i].ImageTransparency, s.move[i].ZIndex = 0.84, 0
		end
	end,
	Frostbite = function(s) for i, color in { "5affc0", "7ae0ff", "5affc0" } do s.move[i] = sprite(s.back, GLOW, H(color)) end end,
	HighRoller = function(s)
		for i = 1, 3 do
			s.move[i] = sprite(s.back, BEAM, H("fff3c0"))
			s.move[i].ImageTransparency = 0.45
		end
	end,
	Outlaw = function(s)
		for i = 1, 3 do s.move[i] = sprite(s.back, BIRD, H("4a2a1a")) end
		s.move.shadow = sprite(s.front, GLOW, Color3.new())
		s.move.weed = sprite(s.front, TUMBLEWEED, WHITE)
	end,
	Undertaker = function(s)
		for i = 1, 3 do s.move[i] = sprite(s.back, BIRD, H("140f30")) end
		local flash = Instance.new("Frame")
		flash.Size, flash.BorderSizePixel, flash.BackgroundColor3, flash.BackgroundTransparency = UDim2.fromScale(1, 1), 0, H("dfe4ff"), 1
		flash.Parent = s.back
		s.move.flash = flash
	end,
	Timber = function(s) for i = 1, 3 do s.move[i] = sprite(s.back, BIRD, H("5a2412")) end end,
	Spinout = function(s)
		local image = sprite(s.back, GLOW, WHITE)
		image.Image, image.ImageRectSize, image.ImageRectOffset, image.ImageTransparency = swirl, Vector2.zero, Vector2.zero, 0.85
		s.move.swirl = image
	end,
	Blowback = function(s)
		for i = 1, 12 do
			local line = Instance.new("Frame")
			line.BorderSizePixel, line.BackgroundColor3 = 0, WHITE
			local gradient = Instance.new("UIGradient")
			gradient.Transparency = NumberSequence.new(1, 0.4)
			gradient.Parent, line.Parent = line, s.back
			s.move[i] = line
		end
	end,
	Portal = function(s) for i = 1, 3 do s.move[i] = sprite(s.back, BIRD, H("4a2a1a")) end end,
	-- The outfits.
	BoneRider = function(s) for i = 1, 4 do s.move[i] = sprite(s.front, GLOW, H("9dffd8")) end end, -- lost souls
	StarRider = function(s)
		for i = 1, 26 do s.move[i] = dot(s.back, WHITE) end
		s.move.streak = Instance.new("Frame")
		s.move.streak.BorderSizePixel, s.move.streak.BackgroundColor3, s.move.streak.Rotation = 0, WHITE, -24
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent, s.move.streak.Parent = s.move.streak, s.back
	end,
	Vaquero = function(s) s.move.lamp = sprite(s.front, GLOW, H("ffc060")) end, -- the lantern in the arcade
	RodeoStar = function(s)
		for i = 1, 5 do s.move[i] = sprite(s.front, STAR, WHITE) end -- cameras in the crowd
		for i = 6, 9 do s.move[i] = sprite(s.front, GLOW, H("ffe08a")) end -- light running up the arch
	end,
	Bandit = function(s) s.move.beam = sprite(s.back, BEAM, H("ffe9a8")) end, -- they are looking for him
	BountyHunter = function(s)
		for i = 1, 3 do s.move[i] = sprite(s.front, BIRD, H("4a2a1a")) end
		s.move.weed = sprite(s.front, TUMBLEWEED, WHITE)
	end,
	Engineer = function(s) for i = 1, 8 do s.move[i] = sprite(s.back, GLOW, WHITE) end end, -- smoke
	Prospector = function(s) s.move.lamp = sprite(s.front, GLOW, H("ffc860")) end,
	-- The Star packs: Stars hop out of the pile and fall back in; fires and lanterns flicker.
	Handful = function(s) hoppers(s, 1) end,
	Sack = function(s)
		hoppers(s, 3)
		s.move.fire = sprite(s.front, GLOW, H("ff9a40"))
	end,
	Strongbox = function(s)
		hoppers(s, 4)
		s.move.left, s.move.right = sprite(s.front, GLOW, H("ffc060")), sprite(s.front, GLOW, H("ffc060"))
	end,
	Vault = function(s)
		hoppers(s, 7)
		s.move.door = sprite(s.front, GLOW, H("ffd880"))
	end,
}

local function birds(s: Scene, t: number, speed: number, high: number, size: number, flap: number)
	for i = 1, 3 do
		at(s, s.move[i], ((t * speed + i * 0.09 + (i % 2) * 0.05) % 1.3 - 0.15) * s.w, s.h * (high + i * 0.05) + math.sin(t + i * 2) * 7, size, size * (0.45 + 0.4 * math.sin(t * flap + i * 2)))
	end
end

local function aurora(s: Scene, t: number, alpha: number)
	for i, light in ipairs(s.move) do
		at(s, light, s.w * (0.18 + 0.32 * (i - 1) + 0.1 * math.sin(t * (0.5 + i * 0.13) + i * 2)), s.h * (0.24 + 0.05 * math.sin(t * 0.8 + i)), s.w * (0.95 + 0.15 * math.sin(t * 0.7 + i)), s.h * (0.62 + 0.16 * math.sin(t * 1.1 + i * 3)))
		light.ImageTransparency = alpha
	end
end

local MOVE: { [string]: (Scene, number) -> () } = {
	Hellfire = function(s, t)
		for i, comet in ipairs(s.move) do
			local c = (t * 0.2 + i * 0.35) % 1
			comet.tail.Visible, comet.head.Visible = c < 0.42, c < 0.42
			if c >= 0.42 then continue end
			local k = c / 0.42
			local x, y = s.w * (1.1 - i * 0.26) - k * s.h * 0.75, -40 + k * s.h * 0.95
			at(s, comet.head, x, y, 15, 15)
			at(s, comet.tail, x + 46, y - 58, 150, 8)
		end
		s.move.heat.ImageTransparency = 0.62 - 0.14 * math.sin(t * 2.6)
		at(s, s.move.heat, s.w / 2, s.h * 1.06, s.w * 1.5, s.h * 0.62)
	end,
	Mirage = function(s, t) aurora(s, t, 0.62) end,
	Mythic = function(s, t)
		for i = 1, 10 do
			local turn = i * 36 + t * 9
			local a, long = math.rad(turn), s.w * 0.62
			at(s, s.move[i], s.w * 0.7 - math.sin(a) * long / 2, s.h * 0.48 + math.cos(a) * long / 2, long * (0.2 + 0.05 * math.sin(t + i * 2)), long)
			s.move[i].Rotation = turn
		end
	end,
	VIP = function(s, t)
		for i = 1, 10 do
			local turn = i * 36 + t * 7
			local a, long = math.rad(turn), s.w * 0.6
			at(s, s.move[i], s.w * 0.757 - math.sin(a) * long / 2, s.h * 0.46 + math.cos(a) * long / 2, long * 0.24, long)
			s.move[i].Rotation = turn
		end
	end,
	Frostbite = function(s, t) aurora(s, t * 0.7, 0.5) end,
	HighRoller = function(s, t)
		for i, spot in { { 0.12, 0, -32 }, { 0.5, 2, 6 }, { 0.9, 4, 29 } } do
			local beam, turn = s.move[i], spot[3] - math.sin(t * 1.1 + spot[2]) * 22
			local a, long = math.rad(turn), s.h * 1.3
			-- it hangs from its top end
			at(s, beam, s.w * spot[1] - math.sin(a) * long / 2, -30 + math.cos(a) * long / 2, s.h * 0.62, long)
			beam.Rotation = turn
		end
	end,
	Outlaw = function(s, t)
		birds(s, t, 0.05, 0.13, s.h * 0.08, 5)
		local r, bounce = s.h * 0.075, math.abs(math.sin(t * 3.4))
		local x = ((t * 0.17) % 1.4 - 0.2) * s.w
		at(s, s.move.weed, x, s.h * 0.93 - r - bounce * s.h * 0.12, r * 2.2, r * 2.2)
		s.move.weed.Rotation = t * 286 % 360
		at(s, s.move.shadow, x, s.h * 0.94, r * (3.2 - bounce), r * 0.7)
		s.move.shadow.ImageTransparency = 0.45 + 0.3 * bounce
	end,
	Undertaker = function(s, t)
		birds(s, t, 0.16, 0.14, 34, 13)
		local c = t % 5.3
		s.move.flash.BackgroundTransparency = if c < 0.09 then 0.6 elseif c > 0.17 and c < 0.3 then 0.75 else 1
	end,
	Timber = function(s, t)
		for i = 1, 3 do
			local a = t * 0.8 + i * 2.1
			at(s, s.move[i], s.w * 0.5 + math.cos(a) * s.w * 0.34, s.h * 0.27 + math.sin(a) * s.h * 0.05, 38, 20 + 9 * math.sin(t * 3 + i))
		end
	end,
	Spinout = function(s, t)
		at(s, s.move.swirl, s.w / 2, s.h * 0.44, s.h * 1.25, s.h * 1.25)
		s.move.swirl.Rotation = t * 60 % 360
	end,
	Blowback = function(s, t)
		for i, line in ipairs(s.move) do
			local r = (i * 0.618) % 1
			local long = 90 + r * 170
			at(s, line, (t * (620 + r * 700) + r * 3000) % (s.w + long * 2) - long * 2, s.h * ((i * 0.381) % 1) * 0.7, long, 2 + r * 4)
		end
	end,
	BoneRider = function(s, t)
		for i, soul in ipairs(s.move) do
			local u = (t * 0.13 + i * 0.27) % 1
			local size = (70 + i * 14) * (1 - 0.4 * u)
			at(s, soul, s.w * ({ 0.1, 0.88, 0.17, 0.95 })[i] + math.sin(t * 1.3 + i * 2) * 14, s.h * (0.72 - 0.62 * u), size * 0.7, size * 1.5)
			soul.ImageTransparency = 1 - 0.55 * math.sin(u * math.pi)
		end
	end,
	StarRider = function(s, t)
		for i = 1, 26 do
			local star = s.move[i]
			local size = 2 + (i * 0.618 % 1) * 3
			at(s, star, s.w * (i * 0.754 % 1), s.h * 0.5 * (i * 0.569 % 1), size, size)
			star.BackgroundTransparency = 0.45 + 0.45 * math.sin(t * (1 + i % 4) + i)
		end
		local u = t % 4.2 / 0.7
		s.move.streak.Visible = u < 1
		at(s, s.move.streak, s.w * (0.95 - 0.8 * u), s.h * (0.12 + 0.12 * u), 90, 3)
	end,
	Vaquero = function(s, t)
		at(s, s.move.lamp, s.w * 0.873, s.h * 0.45, 84, 84)
		s.move.lamp.ImageTransparency = 0.45 + 0.12 * math.sin(t * 7) + 0.07 * math.sin(t * 11.3)
	end,
	RodeoStar = function(s, t)
		for i = 1, 5 do
			local round = math.floor(t * 1.1 + i * 0.37)
			local u = (t * 1.1 + i * 0.37) % 1 / 0.22
			s.move[i].Visible = u < 1
			local size = 46 * math.sin(math.min(u, 1) * math.pi)
			at(s, s.move[i], s.w * ((round * 0.618 + i * 0.29) % 1), s.h * (0.24 + 0.22 * ((round * 0.381 + i * 0.17) % 1)), size, size)
		end
		for i = 6, 9 do -- from bulb to bulb, up both sides; the top is behind her hat
			local bulb = (math.floor(t * 7) + (i // 8) * 4) % 8 - 3
			local a = math.rad(15 * math.max(bulb, 0))
			local side = if i % 2 == 0 then -1 else 1
			at(s, s.move[i], s.w / 2 + side * s.h * 0.24 * math.cos(a), s.h * (0.411 - 0.24 * math.sin(a) + 0.061 * math.max(-bulb, 0)), 52, 52)
			s.move[i].ImageTransparency = 0.15
		end
	end,
	Bandit = function(s, t)
		local turn = 180 + 34 * math.sin(t * 0.7)
		local a, long = math.rad(turn), s.h * 0.75
		at(s, s.move.beam, s.w * 0.82 - math.sin(a) * long / 2, s.h * 0.5 + math.cos(a) * long / 2, s.h * 0.3, long)
		s.move.beam.Rotation, s.move.beam.ImageTransparency = turn, 0.55
	end,
	BountyHunter = function(s, t)
		for i = 1, 3 do -- vultures, round and round
			local a = -t * 0.7 + i * 2.1
			at(s, s.move[i], s.w * 0.5 + math.cos(a) * s.w * 0.2, s.h * 0.172 + math.sin(a) * s.h * 0.018, 34, 17 + 8 * math.sin(t * 2.4 + i))
		end
		local r, bounce = 24, math.abs(math.sin(t * 2.9))
		at(s, s.move.weed, (1.25 - (t * 0.21) % 1.6) * s.w, s.h * 0.78 - bounce * 30, r * 2, r * 2)
		s.move.weed.Rotation = -t * 240 % 360
	end,
	Engineer = function(s, t)
		for i, puff in ipairs(s.move) do
			local u = (t * 0.28 + i / 8) % 1
			local size = 34 + 90 * u -- out of the chimney
			at(s, puff, s.w * (0.82 - 0.62 * u) + math.sin(i * 5) * 6 * u, s.h * (0.19 - 0.15 * u ^ 0.7), size, size)
			puff.ImageTransparency = 0.15 + 0.85 * u
		end
	end,
	Prospector = function(s, t)
		local size = 210 + 16 * math.sin(t * 7) + 10 * math.sin(t * 11.3)
		at(s, s.move.lamp, s.w * 0.5, s.h * 0.41, size, size)
		s.move.lamp.ImageTransparency = 0.42
	end,
	Portal = function(s, t) birds(s, t, 0.03, 0.06, 30, 7) end,
	Handful = function(s, t) hop(s, t, 0.42, 0.12) end,
	Sack = function(s, t)
		hop(s, t, 0.38, 0.3)
		flicker(s, s.move.fire, t, 0.165, 0.54, 120)
	end,
	Strongbox = function(s, t)
		hop(s, t, 0.46, 0.42)
		flicker(s, s.move.left, t, 0.12, 0.13, 110)
		flicker(s, s.move.right, t + 2, 0.88, 0.13, 110)
	end,
	Vault = function(s, t)
		hop(s, t, 0.5, 0.55)
		local size = 250 + 20 * math.sin(t * 1.6)
		at(s, s.move.door, s.w * 0.5, s.h * 0.24, size, size)
		s.move.door.ImageTransparency = 0.68
	end,
}

function ShopArt.scene(frame: any): Scene
	local design = frame:GetAttribute("Design") :: Vector2
	local kind = frame:GetAttribute("Fx") :: string
	local fx = FX[kind]
	local s: Scene = { theme = frame:GetAttribute("Theme"), w = design.X, h = design.Y, back = frame.Back, front = frame.Front, land = frame.Land, halo = frame.Halo, bits = {}, move = {} :: any, fx = fx.like or kind }
	kind = s.fx
	for i = 1, math.round(fx.n * math.clamp(s.w * s.h / 280000, 0.5, 1.6)) do
		local color = fx.c[random:NextInteger(1, #fx.c)]
		local object: any
		if kind == "card" then object = sprite(s.front, Vector2.new(i % 4, 1), WHITE)
		elseif kind == "sparkle" then object = sprite(s.front, STAR, color)
		elseif kind == "fog" then object = sprite(s.front, GLOW, color)
		else object = dot(s.front, color) end
		table.insert(s.bits, { object = object, x = rnd(0, s.w), y = if kind == "fog" then rnd(s.h * 0.7, s.h) else rnd(0, s.h), vx = rnd(fx.vx[1], fx.vx[2]), vy = rnd(fx.vy[1], fx.vy[2]), s = rnd(fx.s[1], fx.s[2]), p = rnd(0, 6.3) })
	end
	BUILD[s.theme](s)
	return s
end

function ShopArt.stepScene(s: Scene, dt: number, t: number, lean: Vector2)
	MOVE[s.theme](s, t)
	s.land.Position = UDim2.fromScale(-0.03 + lean.X * 0.012, s.land.Position.Y.Scale)
	s.halo.ImageTransparency = 0.32 + 0.1 * math.sin(t * 2.6)
	local wind = if s.theme == "Frostbite" then dt * (1 + 2.5 * math.max(0, math.sin(t * 0.9))) else dt
	for _, b in s.bits do
		b.x = (b.x + (b.vx + math.sin(t * 1.6 + b.p) * 10) * wind + 40) % (s.w + 80) - 40
		b.y = (b.y + b.vy * wind + 40) % (s.h + 80) - 40
		local object = b.object
		if s.fx == "card" then
			at(s, object, b.x, b.y, b.s * math.max(0.06, math.abs(math.cos(t * 1.7 + b.p))), b.s) -- turning over
			object.Rotation = math.deg(b.p + t * 0.7) % 360
		elseif s.fx == "sparkle" then
			local a = math.max(0, math.sin(t * 2.4 + b.p))
			at(s, object, b.x, b.y, b.s * a, b.s * a)
			object.ImageTransparency = 1 - a
		elseif s.fx == "fog" then
			at(s, object, b.x, b.y, b.s, b.s)
			object.ImageTransparency = 0.72
		else
			at(s, object, b.x, b.y, b.s, b.s)
			object.BackgroundTransparency = if s.fx == "ember" then 0.35 - 0.35 * math.sin(t * 5 + b.p) else 0.15
		end
	end
end

---------------------------------------------------------------- bursts over a card

type Top = { frame: any, w: number, h: number, bits: { any } }

function ShopArt.top(frame: any): Top
	local design = frame:GetAttribute("Design") :: Vector2
	return { frame = frame, w = design.X, h = design.Y, bits = {} }
end

-- x, y: where on the card. from, to: angles in radians (0 = right, -pi/2 = up).
function ShopArt.spray(top: Top, x: number, y: number, n: number, kind: string, colors: { Color3 }, v0: number, v1: number, from: number, to: number, gravity: number, life: number?)
	for i = 1, n do
		local a, v, color = rnd(from, to), rnd(v0, v1), colors[i % #colors + 1]
		local object: any
		if kind == "star" then object = sprite(top.frame, STAR, color)
		elseif kind == "shard" then object = sprite(top.frame, SHARD, color)
		elseif kind == "flash" then object = sprite(top.frame, FLASH, color)
		elseif kind == "puff" then object = sprite(top.frame, GLOW, color)
		elseif kind == "hole" then object = sprite(top.frame, HOLE, WHITE)
		elseif kind == "card" then object = sprite(top.frame, Vector2.new(i % 4, 1), WHITE)
		elseif kind == "coin" then
			object = sprite(top.frame, GLOW, WHITE)
			object.Image, object.ImageRectSize, object.ImageRectOffset = coinImage, Vector2.zero, Vector2.zero
		else object = dot(top.frame, color) end
		local long = life or rnd(0.45, 0.95)
		local size = if kind == "flash" then 110 elseif kind == "hole" then 76 elseif kind == "card" or kind == "coin" then rnd(34, 50) elseif kind == "star" then rnd(18, 40) elseif kind == "shard" then rnd(16, 34) elseif kind == "puff" then rnd(110, 210) else rnd(5, 13)
		table.insert(top.bits, { object = object, x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v, g = gravity, left = long, life = long, r = rnd(0, 360), q = if v1 > 0 then rnd(-500, 500) else 0, s = size, kind = kind })
	end
end

function ShopArt.stepTop(top: Top, dt: number)
	for i = #top.bits, 1, -1 do
		local b = top.bits[i]
		b.left -= dt
		if b.left <= 0 then
			b.object:Destroy()
			table.remove(top.bits, i)
			continue
		end
		b.vy += b.g * dt
		b.x, b.y, b.r = b.x + b.vx * dt, b.y + b.vy * dt, b.r + b.q * dt
		local size = if b.kind == "ember" or b.kind == "dust" then b.s * (0.3 + b.left / b.life) else b.s
		b.object.Position, b.object.Size, b.object.Rotation = UDim2.fromScale(b.x / top.w, b.y / top.h), UDim2.fromScale(size / top.w, size / top.h), b.r
		local clear = 1 - math.min(1, b.left / b.life * 2)
		if b.object:IsA("ImageLabel") then b.object.ImageTransparency = clear else b.object.BackgroundTransparency = clear end
	end
end

---------------------------------------------------------------- the cases

-- A case on a card. x, y (in parts of its size), turn, wide, tall: what its show does to it, on top of its idle.
type Prize = { frame: any, case: string, x0: number, y0: number, size: number, top: Top, x: number, y: number, turn: number, wide: number, tall: number, bright: number, nextAt: number, busy: boolean }

function ShopArt.prize(frame: any, top: Top, firstAt: number): Prize
	local design = frame:GetAttribute("Design") :: Vector3 -- x, y, size on the card
	return { frame = frame, case = frame:GetAttribute("Case"), x0 = design.X - 8, y0 = design.Y - 8, size = design.Z, top = top, x = 0, y = 0, turn = 0, wide = 1, tall = 1, bright = 0, nextAt = firstAt, busy = false }
end

local function go(seconds: number, fn: (number) -> ())
	local began = os.clock()
	while true do
		local u = clamp01((os.clock() - began) / seconds)
		fn(u)
		if u >= 1 then return end
		RunService.PreRender:Wait()
	end
end

local function start(fn: () -> ())
	for i = #threads, 1, -1 do if coroutine.status(threads[i]) == "dead" then table.remove(threads, i) end end
	table.insert(threads, task.spawn(fn))
end

local function burst(p: Prize, fx: number, fy: number, n: number, kind: string, colors: { Color3 }, v0: number, v1: number, from: number, to: number, gravity: number, life: number?)
	local k = p.size / 330
	ShopArt.spray(p.top, p.x0 + fx * p.size, p.y0 + fy * p.size, n, kind, colors, v0 * k, v1 * k, from, to, gravity, life)
end

local LEAP, LEAP_UP, LEAP_TURN = 0.15, 0.04, 5 -- how much bigger, how much higher, and degrees it follows the mouse
local FIRE = { H("fff0a0"), H("ffb030"), H("ff5a14") }

local SHOW: { [string]: (Prize) -> () } = {
	Portal = function(p) -- the gun kicks and goo flies off
		burst(p, 0.5, 0.5, 26, "dust", { H("8dff4a"), H("d9ff7a"), WHITE }, 200, 620, 0, 6.3, 300)
		go(0.6, function(u)
			local k = math.sin(u * math.pi) * (1 - u * 0.5)
			p.wide, p.tall, p.turn = 1 + 0.12 * k, 1 + 0.12 * k, -14 * k
		end)
	end,
	VIP = function(p) -- the badge swings up proudly and throws off stars
		go(0.35, function(u) p.wide, p.tall = 1 - 0.05 * smooth(u), 1 - 0.05 * smooth(u) end)
		burst(p, 0.5, 0.42, 22, "star", { H("ffd257"), H("fff3b0"), WHITE }, 180, 560, 0, 6.3, 120)
		go(0.9, function(u)
			local k = math.sin(u * math.pi) * (1 - u * 0.4)
			p.wide, p.tall, p.turn = 0.95 + 0.05 * smooth(math.min(1, u * 3)) + 0.08 * k, 0.95 + 0.05 * smooth(math.min(1, u * 3)) + 0.08 * k, 5 * math.sin(u * math.pi * 2) * (1 - u)
		end)
	end,
	Hellfire = function(p) -- rumbles, then erupts and is thrown up by it
		go(0.95, function(u) p.x, p.turn = math.sin(u * 60) * 0.014 * u, math.sin(u * 53) * 2.4 * u end)
		p.x = 0
		burst(p, 0.5, 0.24, 42, "ember", FIRE, 260, 780, -2.5, -0.64, 800)
		go(0.55, function(u)
			p.y, p.turn = -0.07 * math.sin(u * math.pi), -4 * math.sin(u * math.pi)
			if u > 0.45 and p.bright == 0 then
				p.bright = 1
				burst(p, 0.5, 0.24, 20, "ember", FIRE, 200, 560, -2.2, -0.94, 800)
			end
		end)
		p.bright = 0
		burst(p, 0.5, 0.86, 14, "ember", FIRE, 120, 420, -3.1, 0, 600)
		go(0.3, function(u) p.wide, p.tall = 1 + 0.03 * (1 - u), 1 - 0.03 * (1 - u) end)
	end,
	Mirage = function(p) -- splits into three; the ghosts circle it and slide back in
		local ghosts = { p.frame.Ghost1, p.frame.Ghost2 }
		go(3.1, function(u)
			for i, ghost in ghosts do
				local side, a = if i == 1 then -1 else 1, smooth(u) * math.pi * 2
				local out = math.sin(math.min(1, u * 1.02) * math.pi)
				local reach = math.min(1, out * 1.8)
				ghost.Position = UDim2.fromScale(0.5 + (side * math.cos(a) * 0.2 - 0.13) * reach, 0.5 - side * math.sin(a) * 0.13 * reach)
				ghost.Rotation = side * math.cos(a) * 8 * reach
				ghost.ImageTransparency = 1 - 0.62 * reach
			end
		end)
		burst(p, 0.5, 0.5, 22, "star", { WHITE, H("ffd0ff"), H("a8fff0") }, 120, 480, 0, 6.3, 0)
		go(0.5, function(u) p.wide, p.tall = 1 + 0.09 * math.sin(u * math.pi), 1 + 0.09 * math.sin(u * math.pi) end)
	end,
	Mythic = function(p) -- breathes in, bursts into crystals, and settles with a ring of stars
		local colors = {}
		for i, hex in PRISM do colors[i] = H(hex) end
		go(0.8, function(u)
			local k = smooth(u)
			p.wide, p.tall, p.turn = 1 - 0.1 * k, 1 - 0.1 * k, math.sin(u * 44) * 1.6 * u
		end)
		p.turn = 0
		burst(p, 0.5, 0.5, 34, "shard", colors, 260, 820, 0, 6.3, 260)
		burst(p, 0.5, 0.5, 18, "star", { WHITE }, 120, 520, 0, 6.3, 0)
		go(0.7, function(u)
			local k = math.sin(u * math.pi) * (1 - u * 0.4)
			p.wide, p.tall, p.y = 0.9 + 0.1 * smooth(math.min(1, u * 3)) + 0.14 * k, 0.9 + 0.1 * smooth(math.min(1, u * 3)) + 0.14 * k, -0.05 * k
		end)
		burst(p, 0.5, 0.45, 16, "star", colors, 60, 300, 0, 6.3, 0, 1.2)
	end,
	HighRoller = function(p) -- tossed up, rocks a little and lands in a burst of cards
		go(1.5, function(u)
			p.y = -0.1 * math.sin(clamp01(u) * math.pi)
			p.turn = 6 * math.sin(clamp01(u) * math.pi * 2)
		end)
		burst(p, 0.5, 0.72, 20, "card", { WHITE }, 280, 700, -3, -0.14, 800)
		go(0.25, function(u) p.wide, p.tall = 1 + 0.03 * (1 - u), 1 - 0.03 * (1 - u) end)
	end,
	Outlaw = function(p) -- someone is shooting at its feet: it hops from side to side, then tips its hat
		local from = 0
		for i, x in { 0.16, 0.86, 0.3, 0.72 } do
			local to = ({ -0.08, 0.08, -0.06, 0 })[i]
			burst(p, x, 0.9, 1, "flash", { H("fff3a8") }, 0, 0, 0, 1, 0, 0.12)
			burst(p, x, 0.9, 10, "dust", { H("e8c48a"), H("c8935a") }, 130, 400, -2.6, -0.5, 900)
			burst(p, x, 0.92, 1, "hole", { WHITE }, 0, 0, 0, 1, 0, 2.3 - i * 0.3)
			go(0.32, function(u)
				p.x, p.y, p.turn = from + (to - from) * u, -0.13 * math.sin(u * math.pi), (if to > from then 8 else -8) * math.sin(u * math.pi)
			end)
			from = to
		end
		task.wait(0.35)
		go(0.95, function(u) p.turn = -13 * smooth(clamp01(math.min(u, 1 - u) * 3.2)) end)
	end,
	Frostbite = function(p) -- freezes over, strains, and breaks out
		local ice = p.frame.Ice
		local function grow(k: number) -- the picture stays put while its frame opens from the bottom
			ice.Position, ice.Size = UDim2.fromScale(-0.02, 1 - 0.98 * k), UDim2.fromScale(1.04, 0.98 * k)
			ice.Image.Size = UDim2.fromScale(1, 1 / math.max(k, 0.01))
		end
		ice.Visible = true
		go(0.9, function(u) grow(smooth(u)) end)
		go(0.8, function(u)
			p.x, p.turn = math.sin(u * 50) * 0.018 * u, math.sin(u * 43) * 2.6 * u
			ice.Position = UDim2.fromScale(-0.02 + p.x, ice.Position.Y.Scale)
		end)
		p.x, p.turn, ice.Visible = 0, 0, false
		burst(p, 0.5, 0.5, 40, "shard", { WHITE, H("bfeaff"), H("7cc8f5") }, 200, 760, 0, 6.3, 900)
		go(0.45, function(u) p.wide, p.tall = 1 + 0.14 * (1 - u) ^ 2, 1 + 0.14 * (1 - u) ^ 2 end)
	end,
}

-- x, y, turn, size while nothing special happens; every theme moves in its own way.
local IDLE: { [string]: (number) -> (number, number, number, number) } = {
	Portal = function(t) return 0, 0.02 * math.sin(t * 1.5), 3 * math.sin(t * 0.9), 1 end,
	VIP = function(t) return 0, 0.012 * math.sin(t * 1.4), 1.5 * math.sin(t * 0.9), 1 end,
	Hellfire = function(t) return 0, -0.006 * math.sin(t * 5.7), 0, 1 + 0.011 * math.sin(t * 5.7) end,
	Mythic = function(t) return 0, 0.02 * math.sin(t * 1.3), 1.2 * math.sin(t * 0.8), 1 + 0.012 * math.sin(t * 1.3) end,
	Mirage = function(t) return 0.022 * math.sin(t * 0.9), -0.022 * math.cos(t * 0.9), 3 * math.sin(t * 0.9), 1 end,
	HighRoller = function(t) return 0, 0, 5 * math.sin(t * 2.1), 1 end,
	Outlaw = function(t)
		local c = t % 4.4
		return 0, 0, if c > 2.7 and c < 3.3 then -6 * math.sin((c - 2.7) / 0.6 * math.pi) elseif c > 3.3 and c < 3.7 then -3 * math.sin((c - 3.3) / 0.4 * math.pi) else 0, 1
	end,
	Frostbite = function(t)
		local c = t % 2.7
		return if c > 1.5 and c < 2.4 then 0.01 * math.sin(c * 52) else 0, 0, 0, 1
	end,
}

-- leap: 0, or up to 1 out of its card.
function ShopArt.stepPrize(p: Prize, t: number, lean: Vector2, shows: boolean, leap: number)
	if shows and not p.busy and t >= p.nextAt then
		p.busy = true
		start(function()
			SHOW[p.case](p)
			p.x, p.y, p.turn, p.wide, p.tall, p.busy, p.nextAt = 0, 0, 0, 1, 1, false, t + rnd(5, 7)
		end)
	end
	local x, y, turn, size = IDLE[p.case](if shows then t else 0)
	if p.busy then x, y, turn, size = x * 0.3, y * 0.3, if p.case == "HighRoller" then turn else turn * 0.3, 1 end
	local case = p.frame.Case
	case.Position = UDim2.fromScale(0.5 + x + p.x - lean.X * 0.02, 0.5 + y + p.y - lean.Y * 0.016 - LEAP_UP * leap)
	case.Size, case.Rotation = UDim2.fromScale(size * p.wide * (1 + LEAP * leap), size * p.tall * (1 + LEAP * leap)), turn + p.turn + lean.X * LEAP_TURN * leap
	local spin = p.frame:FindFirstChild("Spin") -- the portal behind the gun
	if spin then spin.Rotation = -t * 40 % 360 end
	p.frame.Shadow.ImageTransparency = 0.45 - 2.5 * math.min(0, p.y)
end

function ShopArt.resetPrize(p: Prize, firstAt: number)
	p.x, p.y, p.turn, p.wide, p.tall, p.bright, p.busy, p.nextAt = 0, 0, 0, 1, 1, 0, false, firstAt
	for _, name in { "Ghost1", "Ghost2" } do
		local ghost = p.frame:FindFirstChild(name)
		if ghost then ghost.ImageTransparency = 1 end
	end
	local ice = p.frame:FindFirstChild("Ice")
	if ice then ice.Visible = false end
end

---------------------------------------------------------------- start and stop

function ShopArt.stop(tops: { Top })
	for _, thread in threads do if coroutine.status(thread) ~= "dead" then task.cancel(thread) end end
	table.clear(threads)
	for _, top in tops do
		for _, b in top.bits do b.object:Destroy() end
		table.clear(top.bits)
	end
end

function ShopArt.build(gui: any)
	sprites, swirl = gui:GetAttribute("Sprites"), gui:GetAttribute("Swirl")
	coinImage = gui.Menu.Bar.Money.Coin.Image
end

return ShopArt
