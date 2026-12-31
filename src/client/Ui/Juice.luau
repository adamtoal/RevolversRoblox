--!strict
-- What makes the menus move (numbers in Config/UiMotion). Moves only what it is given, and puts it back exactly where it was.
--   Juice.play(object, seconds, pose)  pose(u from 0 to 1) returns dx, dy (pixels), wide, tall (times its size), turn (degrees)
--   Juice.rest(object)                 stops that at once; needed before anything else sets its Position or Size
-- With reduced motion switched on nothing moves and there are no particles.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any

type Pose = (u: number) -> (number, number, number, number, number)
type Run = { home: UDim2, size: UDim2, turn: number, began: number, long: number, pose: Pose, done: (() -> ())? }
type Flight = { object: any, from: Vector2, over: Vector2, target: GuiObject, began: number, life: number, size: Vector2, shrink: number, spin: number, done: () -> () }
type Bit = { object: any, x: number, y: number, vx: number, vy: number, g: number, began: number, life: number, size: number, grow: number, clear: number, turn: number, spin: number, thin: number? }
export type Spring = { top: any, home: UDim2, size: UDim2, y: number, yv: number, goal: number, flat: number, fv: number, press: number, stiff: number, damp: number }

local Juice = {}

local STAR, GLOW = Vector2.new(256, 0), Vector2.zero -- cells of the shop's sheet of small pictures
local STARS = { Color3.fromHex("ffffff"), Color3.fromHex("fff3b0"), Color3.fromHex("ffd257") }
local DUST = { Color3.fromHex("e8cfa0"), Color3.fromHex("cfae78") }
local FIRE = { Color3.fromHex("fff3b0"), Color3.fromHex("ffb52a"), Color3.fromHex("ff7a1a") }
local BACK = Color3.fromHex("8a4d24")

local random = Random.new()
local running: { [GuiObject]: Run } = {}
local bits: { Bit } = {}
local flights: { Flight } = {}
local springs: { [Spring]: boolean } = {}
local last: { [string]: string } = {}
local layer: ScreenGui? = nil

local function still(): boolean return GuiService.ReducedMotionEnabled end
local function rnd(a: number, b: number): number return random:NextNumber(a, b) end
local function out(u: number): number return 1 - (1 - u) ^ 3 end
local function overshoot(u: number): number return 1 + 2.7 * (u - 1) ^ 3 + 1.7 * (u - 1) ^ 2 end
local function wobble(u: number): number return math.exp(-5 * u) * math.sin(u * 20) end -- a hit that rings out

-- One of the names, never the one it gave last time.
function Juice.pick(what: string, names: { string }): string
	local left = {}
	for _, name in names do if name ~= last[what] then table.insert(left, name) end end
	last[what] = if #left > 0 then left[random:NextInteger(1, #left)] else names[1]
	return last[what]
end

---------------------------------------------------------------- moving things

local function apply(object: GuiObject, run: Run, dx: number, dy: number, wide: number, tall: number, turn: number)
	local home, size, anchor = run.home, run.size, object.AnchorPoint
	local x, y = (wide - 1) * (anchor.X - 0.5), (tall - 1) * (anchor.Y - 0.5) -- it grows from its middle
	object.Position = home + UDim2.new(size.X.Scale * x, size.X.Offset * x + dx, size.Y.Scale * y, size.Y.Offset * y + dy)
	object.Size = UDim2.new(size.X.Scale * wide, size.X.Offset * wide, size.Y.Scale * tall, size.Y.Offset * tall)
	object.Rotation = run.turn + turn
end

local function finish(object: GuiObject, run: Run)
	running[object] = nil
	apply(object, run, 0, 0, 1, 1, 0)
	if run.done then run.done() end
end

function Juice.rest(object: GuiObject)
	local run = running[object]
	if run then finish(object, run) end
end

-- wait: seconds before it starts; until then it stands in its first pose. done: also runs when it is stopped.
function Juice.play(object: GuiObject, long: number, pose: Pose, wait: number?, done: (() -> ())?)
	Juice.rest(object)
	if still() then
		if done then done() end
		return
	end
	local run = { home = object.Position, size = object.Size, turn = object.Rotation, began = os.clock() + (wait or 0), long = long, pose = pose, done = done }
	running[object] = run
	apply(object, run, pose(0))
end

---------------------------------------------------------------- small pictures that fly

local function unit(): number return if layer then layer.AbsoluteSize.Y / 900 else 1 end

-- kind: "star", "puff" or "dot". x, y: AbsolutePosition. The rest in pixels of a screen 900 high.
local function bit(kind: string, x: number, y: number, color: Color3, a: number, speed: number, gravity: number, life: number, size: number, grow: number?, clear: number?, wait: number?)
	if layer == nil or still() then return end
	local k, object = unit(), nil :: any
	if kind == "dot" then
		object = Instance.new("Frame")
		object.BackgroundColor3, object.BorderSizePixel = color, 0
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(0.5, 0), object
	else
		object = Instance.new("ImageLabel")
		object.BackgroundTransparency, object.ImageColor3 = 1, color
		object.Image = (Players.LocalPlayer :: any).PlayerGui.Shop:GetAttribute("Sprites")
		object.ImageRectSize, object.ImageRectOffset = Vector2.new(256, 256), if kind == "star" then STAR else GLOW
	end
	object.AnchorPoint, object.Visible, object.Parent = Vector2.new(0.5, 0.5), false, layer
	table.insert(bits, {
		object = object, x = x - layer.AbsolutePosition.X, y = y - layer.AbsolutePosition.Y, vx = math.cos(a) * speed * k, vy = math.sin(a) * speed * k, g = gravity * k,
		began = os.clock() + (wait or 0), life = life, size = size * k, grow = grow or 0, clear = clear or 0, turn = rnd(0, 360), spin = if kind == "star" then rnd(-300, 300) else 0,
	})
end

-- Little stars that jump off the edge of a button, so its text stays readable.
function Juice.stars(object: GuiObject, colors: { Color3 }?)
	local at, size = object.AbsolutePosition, object.AbsoluteSize
	local k = math.clamp(size.Y / unit() / 78, 0.5, 1.1)
	for i = 1, 14 do
		local a = i / 14 * 2 * math.pi + rnd(-0.2, 0.2)
		local x, y = math.cos(a), math.sin(a)
		local far = math.min(size.X / 2 / math.max(math.abs(x), 0.01), size.Y / 2 / math.max(math.abs(y), 0.01))
		bit("star", at.X + size.X / 2 + x * far, at.Y + size.Y / 2 + y * far, (colors or STARS)[i % 3 + 1], a, rnd(90, 210) * k, 260, rnd(0.35, 0.6), rnd(14, 26) * k)
	end
end

-- Dust from under something heavy.
function Juice.dust(object: GuiObject, wait: number?)
	local at, size = object.AbsolutePosition, object.AbsoluteSize
	local n = math.clamp(size.X / unit() // 22, 5, 22)
	local big = math.clamp(size.Y / unit() / 78, 0.5, 1.4)
	for i = 1, n do
		local u = (i - 0.5) / n
		bit("puff", at.X + size.X * u, at.Y + size.Y, DUST[i % 2 + 1], if u < 0.5 then math.pi + rnd(0, 0.5) else -rnd(0, 0.5), rnd(30, 90) * big, -20, rnd(0.35, 0.6), rnd(26, 44) * big, 1.1, 0.35, wait)
	end
end

local function sparks(x: number, y: number, colors: { Color3 }, n: number, from: number, to: number, speed: number, wait: number?)
	for i = 1, n do bit("dot", x, y, colors[i % #colors + 1], rnd(from, to), rnd(0.35, 1) * speed, 420, rnd(0.3, 0.55), rnd(4, 9), nil, nil, wait) end
end

function Juice.unit(): number return unit() end

function Juice.middle(): Vector2 -- of the screen
	local screen = layer :: ScreenGui
	return screen.AbsolutePosition + screen.AbsoluteSize * Vector2.new(0.5, 0.45)
end

function Juice.board(object: GuiObject) object.Parent = layer end -- above every menu

-- Stars and sparks in all directions. x, y: AbsolutePosition.
function Juice.burstAt(x: number, y: number, n: number?)
	for i = 1, n or 16 do
		bit("star", x, y, STARS[i % 3 + 1], rnd(0, 6.3), rnd(260, 900), 300, rnd(0.5, 1), rnd(18, 42))
		bit("dot", x, y, FIRE[i % 3 + 1], rnd(0, 6.3), rnd(200, 1000), 500, rnd(0.4, 0.8), rnd(6, 13))
	end
end

function Juice.sparksAt(object: GuiObject)
	sparks(object.AbsolutePosition.X + object.AbsoluteSize.X / 2, object.AbsolutePosition.Y + object.AbsoluteSize.Y / 2, STARS, 6, 0, 6.3, 260)
end

-- One small spark off a burning fuse; it stays close.
function Juice.fuseAt(object: GuiObject)
	sparks(object.AbsolutePosition.X + object.AbsoluteSize.X / 2, object.AbsolutePosition.Y + object.AbsoluteSize.Y / 2, { FIRE[random:NextInteger(1, 3)] }, 1, -2.4, -0.2, 130)
end

-- Splinters from all over it.
function Juice.shardsAt(object: GuiObject, color: Color3, n: number)
	if layer == nil or still() then return end
	local at, size = object.AbsolutePosition, object.AbsoluteSize
	for i = 1, n do
		local x, y = rnd(0, 1), rnd(0, 1)
		bit("dot", at.X + size.X * x, at.Y + size.Y * y, if i % 2 == 0 then color else color:Lerp(Color3.new(), 0.3), math.atan2(y - 0.7, x - 0.5), rnd(250, 700), 900, rnd(0.5, 0.9), rnd(9, 20))
		local chip = bits[#bits]
		chip.object.UICorner:Destroy()
		chip.thin, chip.spin = rnd(0.3, 0.5), rnd(-600, 600)
	end
end

-- Flies from a place over another to a thing, which may move meanwhile. size: pixels. shrink: times that when it arrives.
function Juice.fly(object: any, from: Vector2, over: Vector2, target: GuiObject, wait: number, life: number, size: Vector2, shrink: number, spin: number, done: () -> ())
	object.AnchorPoint, object.Visible, object.Parent = Vector2.new(0.5, 0.5), false, layer
	table.insert(flights, { object = object, from = from, over = over, target = target, began = os.clock() + wait, life = life, size = size, shrink = shrink, spin = spin, done = done })
end

-- Something arrived in it. For things with a UIScale or without one.
function Juice.bump(object: GuiObject)
	Juice.play(object, 0.28, function(u)
		local s = 1 + 0.32 * (1 - u) ^ 2 * math.cos(u * 8)
		return 0, 0, s, s, 0
	end)
end

-- A new level: the bar shakes, and what is in it bursts up into the badge. Returns how long that takes.
function Juice.overflow(bar: GuiObject, badge: GuiObject, arrived: () -> ())
	if still() then
		arrived()
		return
	end
	Juice.play(bar, 0.4, function(u)
		local q = (1 - u) ^ 2
		return math.sin(u * 70) * 7 * unit() * q, 0, 1 + 0.03 * q, 1 + 0.25 * q, 0
	end)
	local n, at, size = 18, bar.AbsolutePosition, bar.AbsoluteSize
	for i = 1, n do
		local x = at.X + size.X * (i - 0.5) / n
		local drop = Instance.new("Frame")
		drop.BackgroundColor3, drop.BorderSizePixel = if i % 3 == 0 then Color3.new(1, 1, 1) else Color3.fromHex("a8f04e"), 0
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(0.5, 0), drop
		local s = rnd(9, 17) * unit()
		Juice.fly(drop, Vector2.new(x, at.Y + size.Y / 2), Vector2.new(x + rnd(-60, 60) * unit(), at.Y - rnd(90, 200) * unit()), badge, rnd(0, 0.12), Config.OverflowTime * rnd(0.8, 1), Vector2.new(s, s), 0.6, 0, function() end)
	end
	task.delay(Config.OverflowTime, function()
		arrived()
		if badge:IsDescendantOf(game) then Juice.burstAt(badge.AbsolutePosition.X + badge.AbsoluteSize.X / 2, badge.AbsolutePosition.Y + badge.AbsoluteSize.Y / 2, 10) end
	end)
end

---------------------------------------------------------------- light

-- A light runs over it once.
function Juice.sweep(object: GuiObject, tall: number?)
	if still() or object:FindFirstChild("Sweep") then return end
	local light = Instance.new("Frame")
	light.Name, light.BackgroundColor3, light.BorderSizePixel = "Sweep", Color3.new(1, 1, 1), 0
	light.Size, light.ZIndex = UDim2.fromScale(1, tall or 1), 5
	local corner = object:FindFirstChildWhichIsA("UICorner") or object:FindFirstChildWhichIsA("UICorner", true)
	if corner then corner:Clone().Parent = light end
	local band = Instance.new("UIGradient")
	band.Rotation, band.Offset = 18, Vector2.new(-1, 0)
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.36, 1), NumberSequenceKeypoint.new(0.42, 0.45),
		NumberSequenceKeypoint.new(0.58, 0.45), NumberSequenceKeypoint.new(0.64, 1), NumberSequenceKeypoint.new(1, 1),
	})
	band.Parent, light.Parent = light, object
	local move = game:GetService("TweenService"):Create(band, TweenInfo.new(Config.SweepTime, Enum.EasingStyle.Sine), { Offset = Vector2.new(1, 0) })
	move.Completed:Once(function() light:Destroy() end)
	move:Play()
end

-- A glow behind it that fades. bright: 0 to 1.
local function glow(object: GuiObject, color: Color3, bright: number)
	if still() then return end
	local light = Instance.new("ImageLabel")
	light.Name, light.BackgroundTransparency, light.ImageColor3, light.ZIndex = "Glow", 1, color, -1
	light.Image = (Players.LocalPlayer :: any).PlayerGui.Shop:GetAttribute("Sprites")
	light.ImageRectSize, light.ImageRectOffset = Vector2.new(256, 256), GLOW
	light.AnchorPoint, light.Position, light.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(2.7, 2.7)
	light.ImageTransparency = 1 - bright
	light.Parent = object
	local fade = game:GetService("TweenService"):Create(light, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { ImageTransparency = 1 })
	fade.Completed:Once(function() light:Destroy() end)
	fade:Play()
end

---------------------------------------------------------------- moments

-- A button without a Top gives way.
function Juice.nudge(object: GuiObject)
	if running[object] then return end
	Juice.play(object, Config.FlatTime, function(u)
		local q = Config.FlatSquash * math.cos(u * 9) * (1 - u) ^ 2
		return 0, 0, 1 - q, 1 - q, 0
	end)
end

-- A menu falls in and bounces. rock: it holds nothing that scrolls (a turned list can't cut off its cards).
function Juice.drop(object: GuiObject, rock: boolean)
	local far = object.AbsoluteSize.Y * 1.1
	local small = object.AbsoluteSize.Y < 860 * unit()
	local side = if random:NextInteger(0, 1) == 0 then 1 else -1
	Juice.play(object, Config.DropTime, function(u)
		local y
		if u < 0.42 then y = -far * (1 - 0.45 * u / 0.42 - 0.55 * (u / 0.42) ^ 2)
		else
			local v = (u - 0.42) / 0.58
			y = -far * 0.045 * math.abs(math.sin(v * 2 * math.pi)) * (1 - v) ^ 2
		end
		local turn = if not rock then 0 elseif u < 0.42 then side * Config.DropRock else side * Config.DropRock * math.cos((u - 0.42) * 16) * (1 - (u - 0.42) / 0.58) ^ 2
		return 0, y, 1, 1, turn
	end)
	if small and not still() then
		task.delay(Config.DropTime * 0.42, function()
			if object:IsDescendantOf(game) and running[object] then Juice.dust(object) end
		end)
	end
end

function Juice.rise(object: GuiObject)
	Juice.play(object, 0.26, function(u) return 0, Config.DealRise * unit() * (1 - overshoot(u)), 1, 1, 0 end)
end

-- Cards come in one after another, those that can be seen. way: "Deal", "Slide", "Pop" or "Flip". side: 1 = Slide comes from the right.
function Juice.cards(list: { any }, window: GuiObject, way: string, side: number?)
	if still() then return end
	local top, high = window.AbsolutePosition.Y, window.AbsoluteSize.Y
	local left, wide = window.AbsolutePosition.X, window.AbsoluteSize.X
	local seen = {}
	for _, card in list do
		Juice.rest(card)
		local at, size = card.AbsolutePosition, card.AbsoluteSize
		if card.Visible and at.Y < top + high and at.Y + size.Y > top and at.X < left + wide and at.X + size.X > left then table.insert(seen, card) end
	end
	table.sort(seen, function(a, b)
		local p, q = a.AbsolutePosition, b.AbsolutePosition
		return if math.abs(p.Y - q.Y) > 2 then p.Y < q.Y else p.X < q.X
	end)
	local spec = Config.Cards[way]
	local wait = math.min(spec.Wait, Config.Longest / math.max(#seen, 1))
	for i, card in seen do
		local lean = rnd(-14, 14)
		local down, across = top + high - card.AbsolutePosition.Y + 0.4 * card.AbsoluteSize.Y, (side or 1) * wide * 1.05
		if way == "Deal" then
			Juice.play(card, spec.Time, function(u) return 0, down * (1 - out(u)), 1, 1, lean * (1 - out(u)) end, i * wait)
		elseif way == "Slide" then
			Juice.play(card, spec.Time, function(u) return across * (1 - overshoot(u)), 0, 1, 1, 0 end, i * wait)
		elseif way == "Pop" then
			Juice.play(card, spec.Time, function(u)
				local s = math.max(overshoot(u), 0.01)
				return 0, 0, s, s, lean * 0.5 * (1 - out(u))
			end, i * wait)
		else -- its wooden back first, then it turns around
			local back = Instance.new("Frame")
			back.Name, back.BackgroundColor3, back.BorderSizePixel, back.Size, back.ZIndex = "Back", BACK, 0, UDim2.fromScale(1, 1), 10
			local corner = card:FindFirstChildWhichIsA("UICorner")
			if corner then corner:Clone().Parent = back end
			back.Parent = card
			Juice.play(card, spec.Time, function(u)
				if u >= 0.5 then back.Visible = false end
				return 0, 0, math.max(math.abs(math.cos(u * math.pi)), 0.01), 1 + 0.08 * math.sin(u * math.pi), 0
			end, i * wait, function() back:Destroy() end)
		end
	end
end

-- A gun is picked in the Loadout: it kicks as if it was fired, or a light runs over its card.
function Juice.picked(card: any, colors: { Color3 }, rarity: string)
	if still() then return end
	local icon = card.Icon
	local way = if icon.Visible then Juice.pick("Gun", { "Fire", "Shine" }) else "Shine"
	card.ZIndex = 2
	local function done() card.ZIndex = 1 end
	if way == "Fire" then
		Juice.play(card, 0.3, function(u) return 0, 0, 1 - 0.06 * wobble(u), 1 - 0.06 * wobble(u), 0 end, 0, done)
		Juice.play(icon, Config.PickTime, function(u)
			local lift = math.sin(math.min(u * 1.15, 1) * math.pi) ^ 0.6
			local kick = if u < 0.12 then 0 elseif u < 0.2 then (u - 0.12) / 0.08 else (1 - (u - 0.2) / 0.8) ^ 2
			return -0.09 * icon.AbsoluteSize.X * kick, -0.07 * icon.AbsoluteSize.Y * lift, 1 + 0.14 * lift, 1 + 0.14 * lift, -26 * kick
		end)
		local at, size = icon.AbsolutePosition, icon.AbsoluteSize
		local x, y, wait = at.X + size.X * 0.97, at.Y + size.Y * 0.3, Config.PickTime * 0.12
		bit("puff", x, y, FIRE[1], 0, 20, 0, 0.18, 62, 0.8, 0, wait)
		bit("puff", x, y, DUST[1], -0.4, 40, -30, 0.5, 40, 1.3, 0.4, wait)
		sparks(x, y, FIRE, 9, -0.7, 0.35, 300, wait)
	else
		Juice.play(card, Config.PickTime, function(u)
			local s = 1 + 0.1 * math.sin(math.min(u * 1.6, 1) * math.pi) + 0.02 * wobble(u)
			return 0, 0, s, s, 0
		end, 0, done)
		Juice.sweep(card)
		glow(card, colors[1], Config.Glow[rarity] or 0.25)
		local at, size = card.AbsolutePosition, card.AbsoluteSize
		for i = 1, math.floor(3 + 9 * (Config.Glow[rarity] or 0.25)) do
			bit("dot", at.X + size.X * rnd(0, 1), at.Y + size.Y * rnd(0, 1), colors[i % 2 + 1], -math.pi / 2 + rnd(-0.6, 0.6), rnd(50, 140), 40, rnd(0.35, 0.65), rnd(4, 9))
		end
	end
end

-- The filter that was pressed lights up in the same way as its cards come in. from: the one that was lit.
function Juice.filter(button: any, from: any, way: string)
	button.ZIndex = 2
	local function done() button.ZIndex = 1 end
	if way == "Slide" then
		local a, b = from.AbsolutePosition.X + from.AbsoluteSize.X / 2, button.AbsolutePosition.X + button.AbsoluteSize.X / 2
		local wide = from.AbsoluteSize.X / math.max(button.AbsoluteSize.X, 1)
		Juice.play(button.Lit, 0.26, function(u)
			local v = 1 - overshoot(u)
			return (a - b) * v, 0, 1 + (wide - 1) * v, 1, 0
		end, 0, done)
	else
		Juice.play(button, 0.36, function(u)
			if way == "Pop" then
				local s = 1 + 0.22 * wobble(u)
				return 0, 0, s, s, 0
			end
			return 0, 0, 1, math.max(math.abs(math.cos(u * math.pi)), 0.05), 0
		end, 0, done)
	end
end

-- A small star that lights up on a corner of something.
function Juice.glint(object: GuiObject)
	local at, size, x, y = object.AbsolutePosition, object.AbsoluteSize, rnd(0.6, 0.82), rnd(0.18, 0.4)
	bit("star", at.X + size.X * x, at.Y + size.Y * y, STARS[1], 0, 0, 0, Config.GlintTime, 26, -2)
end

---------------------------------------------------------------- springs (Ui/ButtonFx)

function Juice.spring(top: any): Spring
	return { top = top, home = top.Position, size = top.Size, y = 0, yv = 0, goal = 0, flat = 0, fv = 0, press = 0, stiff = 900, damp = 30 }
end

function Juice.wake(spring: Spring) springs[spring] = true end

local function stepSpring(s: Spring, dt: number)
	local left = math.min(dt, 1 / 15)
	while left > 0 do -- small steps, so a slow frame can't blow it up
		local h = math.min(left, 1 / 240)
		s.yv += ((s.goal - s.y) * s.stiff - s.yv * s.damp) * h
		s.fv += ((s.press - s.flat) * s.stiff - s.fv * s.damp) * h
		s.y += s.yv * h
		s.flat += s.fv * h
		left -= h
	end
	if math.abs(s.yv) + math.abs(s.fv) < 0.01 and math.abs(s.goal - s.y) + math.abs(s.press - s.flat) < 0.001 then
		s.y, s.flat, s.yv, s.fv = s.goal, s.press, 0, 0
		springs[s] = nil
	end
	local wide, tall = 1 + s.flat * 0.5, 1 - s.flat
	s.top.Size = UDim2.new(s.size.X.Scale * wide, s.size.X.Offset, s.size.Y.Scale * tall, s.size.Y.Offset)
	s.top.Position = s.home + UDim2.fromScale(s.size.X.Scale * (1 - wide) / 2, s.y + s.size.Y.Scale * (1 - tall) / 2)
end

---------------------------------------------------------------- every frame

local function stepFlights()
	local now = os.clock()
	for i = #flights, 1, -1 do
		local f = flights[i]
		local u = (now - f.began) / f.life
		if u < 0 then continue end
		if u >= 1 or not f.target:IsDescendantOf(game) then
			f.object:Destroy()
			table.remove(flights, i)
			f.done()
			continue
		end
		local to, v = f.target.AbsolutePosition + f.target.AbsoluteSize / 2, u * u * (1.6 - 0.6 * u) * 0.75 + u * 0.25 -- quickly out, a moment in the air, faster and faster in
		local at = f.from:Lerp(f.over, v):Lerp(f.over:Lerp(to, v), v) - (layer :: ScreenGui).AbsolutePosition
		local size = f.size * (math.min(1, 0.5 + u * 4) * (1 + (f.shrink - 1) * v))
		f.object.Visible = true
		f.object.Position, f.object.Size, f.object.Rotation = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(size.X, size.Y), f.spin * u
	end
end

local function step(dt: number)
	local now = os.clock()
	for object, run in running do
		if object.Parent == nil then
			running[object] = nil
			if run.done then run.done() end
			continue
		end
		local u = (now - run.began) / run.long
		if u >= 1 then finish(object, run) elseif u > 0 then apply(object, run, run.pose(u)) end
	end
	for spring in springs do stepSpring(spring, dt) end
	stepFlights()
	for i = #bits, 1, -1 do
		local b = bits[i]
		local t = now - b.began
		if t < 0 then continue end
		local u = t / b.life
		if u >= 1 then
			b.object:Destroy()
			bits[i] = bits[#bits]
			bits[#bits] = nil
			continue
		end
		local size = if b.grow > 0 then b.size * (1 + b.grow * out(u)) elseif b.grow < 0 then b.size * math.sin(u * math.pi) else b.size * (1 - u ^ 3)
		b.object.Visible = true
		b.object.Position = UDim2.fromOffset(b.x + b.vx * out(u) * b.life * 0.6, b.y + b.vy * out(u) * b.life * 0.6 + b.g * t * t / 2)
		b.object.Size, b.object.Rotation = UDim2.fromOffset(size, size * (b.thin or 1)), b.turn + b.spin * t
		if b.object:IsA("ImageLabel") then b.object.ImageTransparency = if b.grow > 0 then b.clear + (1 - b.clear) * u else math.max(0, u * 3 - 2) end
	end
end

local screen = Instance.new("ScreenGui") -- above every menu; takes no clicks
screen.Name, screen.DisplayOrder, screen.ResetOnSpawn = "Juice", 60, false
screen.ScreenInsets, screen.ZIndexBehavior = Enum.ScreenInsets.None, Enum.ZIndexBehavior.Sibling
screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
layer = screen
RunService.PreRender:Connect(step)

return Juice
