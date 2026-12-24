--!strict
-- The ways a won skin can burst out of the case. Three for each tier, and rarer tiers get longer and bigger ones.
-- To add one: write a function that takes `o` and add it to CaseOpenings.tiers. It starts with the wheel stopped on
-- the won card, and must end with the gun on stage (o.hit, then arrive). CaseController picks one at random, never
-- the same twice in a row.
--   o.play(seconds, fn)  runs fn(0..1) every frame, then continues      o.also(fn)  runs fn next to the opening
--   o.stage              CaseStage: shot (camera, gun, light), fire, burst
--   o.veil(0..1)         the dark sheet over the stage while the wheel shows
--   o.sound.play(name)   CaseSounds; o.hit plays the win by itself
--   o.wheel, o.card, o.bullet, o.fx    the parts on screen               o.hit(power)  the big moment
-- Everything is worked out from elapsed time, so it looks the same at any frame rate.

local CaseOpenings = {}

type O = any
local TAU = math.pi * 2
local random = Random.new()

local function out(u: number): number return 1 - (1 - u) ^ 3 end
local function outSoft(u: number): number return 1 - (1 - u) ^ 5 end
local function back(u: number): number return 1 + 2.7 * (u - 1) ^ 3 + 1.7 * (u - 1) ^ 2 end -- goes past, then settles
local function lerp(a: number, b: number, u: number): number return a + (b - a) * u end

-- The gun flies in from `from` (a CFrame, seen from its resting place) while turning, and settles.
local function arrive(o: O, seconds: number, from: Vector3, axis: Vector3, turns: number)
	o.stage.showGun(o.template)
	o.play(seconds, function(u)
		local move, turn = back(math.min(u / 0.6, 1)), outSoft(u)
		o.stage.shot.gun = CFrame.new(from * (1 - move)) * CFrame.fromAxisAngle(axis, turns * TAU * (1 - turn))
	end)
	o.stage.shot.gun = CFrame.identity
end

-- The won card lifts, trembles and heats up while the bullet cocks back.
local function build(o: O, seconds: number, power: number)
	o.sound.play("Cock")
	o.play(seconds, function(u)
		local shake = u * u * 0.004 * power
		o.card.Position = UDim2.fromScale(0.5 + random:NextNumber(-shake, shake), 0.5 + random:NextNumber(-shake, shake))
		o.card.Scale.Scale = 1.17 - 0.09 * u * u
		o.card.Hot.BackgroundTransparency = 1 - 0.85 * u ^ 3
		o.bullet.Position = UDim2.fromScale(o.bulletX, o.bulletY - 0.055 * math.sin(math.min(1, u * 1.1) * math.pi / 2))
	end)
end

local function slam(o: O)
	o.play(0.07, function(u) o.bullet.Position = UDim2.fromScale(o.bulletX, o.bulletY - 0.055 + 0.12 * u) end)
end

local function newFrame(o: O, color: Color3, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint, f.BorderSizePixel, f.BackgroundColor3 = Vector2.new(0.5, 0.5), 0, color
	f.Position, f.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	f.Parent = o.fx
	return f
end

local function cards(o: O): { any } -- copies of the cards in view, loose on the screen
	local list = {}
	for i = -2, 2 do
		if i ~= 0 then
			local card = o.newCard(o.skinAt(i))
			card.AnchorPoint = Vector2.new(0.5, 0.5)
			card.Position, card.Size = UDim2.fromScale(0.5 + i * 306 / 1600, 0.5), UDim2.fromScale(290 / 1600, 220 / 900)
			card.Parent = o.fx
			table.insert(list, { card = card, x = i * 306 / 1600 })
		end
	end
	return list
end

---------------------------------------------------------------- Common and Rare: quick and punchy

-- The bullet strikes the card and the gun whirls out.
local function strike(o: O)
	build(o, 0.4, 1)
	slam(o)
	o.stage.bang()
	o.hit(0.8)
	arrive(o, 1, Vector3.new(0, -0.3, -14), Vector3.yAxis, -1)
end

-- The card flips over like a playing card and the gun comes twirling off a finger.
local function twirl(o: O)
	local size = o.card.Size
	for i = 1, 3 do
		o.sound.play("Whoosh", 0.9 + 0.15 * i)
		o.play(0.2 - 0.04 * i, function(u)
			o.card.Size = UDim2.fromScale(size.X.Scale * math.abs(math.cos(u * math.pi)), size.Y.Scale)
			o.card.Hot.BackgroundTransparency = 1 - 0.3 * (i - 1 + u)
		end)
	end
	o.hit(0.7)
	arrive(o, 1.1, Vector3.new(0.4, -2.2, 0), Vector3.zAxis, 3)
end

-- The card falls out of the case; a beat later the gun drops in from above and bounces.
local function drop(o: O)
	o.sound.play("Whoosh", 0.8)
	o.play(0.45, function(u)
		o.card.Position = UDim2.fromScale(0.5 + 0.02 * u, 0.5 + 0.75 * u * u - 0.12 * u)
		o.card.Rotation = 35 * u * u
		o.wheel.GroupTransparency = math.clamp(u * 2 - 1, 0, 1)
	end)
	o.stage.showGun(o.template)
	o.stage.shot.gun = CFrame.new(0, 5, 0)
	o.play(0.22, function(u) o.stage.shot.gun = CFrame.new(0, 5 * (1 - u * u), 0) * CFrame.Angles(0, 0, 0.5 * (1 - u)) end)
	o.hit(0.8)
	o.play(0.75, function(u)
		local hop = math.abs(math.sin(u * TAU)) * (1 - u) ^ 2
		o.stage.shot.gun = CFrame.new(0, 0.75 * hop, 0) * CFrame.Angles(0, 0, 0.35 * math.sin(u * TAU * 1.5) * (1 - u) ^ 2)
	end)
end

---------------------------------------------------------------- Epic: a small scene

-- Six shots are fanned into the card; light leaks from every hole until it gives.
local function sixShots(o: O)
	for i = 1, 6 do
		local a = i / 6 * TAU - 2.2
		local x, y = 0.5 + math.cos(a) * 0.058, 0.5 + math.sin(a) * 0.075
		o.stage.bang()
		o.flash(0.25)
		local ray = newFrame(o, o.color:Lerp(Color3.new(1, 1, 1), 0.5), x, y, 0.5, 0.012)
		ray.Rotation, ray.AnchorPoint = 0, Vector2.new(0.5, 0.5)
		local fade = Instance.new("UIGradient") -- only the half that points outward shows
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.49, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(1, 1) })
		fade.Parent = ray
		ray.Rotation = math.deg(math.atan2(math.sin(a) * 9, math.cos(a) * 16))
		local hole = newFrame(o, Color3.fromHex("1a0c06"), x, y, 0.0125, 0.0222)
		local round, edge = Instance.new("UICorner"), Instance.new("UIStroke")
		round.CornerRadius, round.Parent = UDim.new(0.5, 0), hole
		edge.StrokeSizingMode, edge.Thickness, edge.Color, edge.Parent = Enum.StrokeSizingMode.ScaledSize, 0.2, Color3.new(1, 1, 1), hole
		o.play(if i < 6 then 0.17 else 0.42, function(u)
			local kick = (1 - u) ^ 2
			o.card.Rotation = (if i % 2 == 0 then 6 else -6) * kick
			o.card.Scale.Scale = 1.17 - 0.1 * kick
			o.card.Hot.BackgroundTransparency = 1 - (i - 1 + u) / 6 * 0.75
		end)
	end
	o.fx:ClearAllChildren()
	o.hit(1.1)
	arrive(o, 1.3, Vector3.new(0, 0, -20), Vector3.new(0.15, 1, 0).Unit, -2)
end

-- Lights out. Only the gun's own glow, up close along the barrel, then everything comes on with a shot.
local function blackout(o: O)
	local shot = o.stage.shot
	o.sound.play("Lights")
	o.play(0.25, function(u)
		o.wheel.GroupTransparency, shot.dark = u, u
		o.veil(1 - u)
	end)
	o.stage.showGun(o.template)
	o.play(1.7, function(u)
		shot.zoom, shot.roll = lerp(0.3, 0.36, u), lerp(0.12, -0.05, u)
		shot.x, shot.y = lerp(1.15, -0.6, u), lerp(0.25, 0.05, u)
		shot.yaw = lerp(0.75, -0.35, u)
	end)
	o.stage.fire()
	o.hit(1.1)
	o.play(0.9, function(u)
		local v = back(math.min(u / 0.7, 1))
		shot.dark, shot.zoom, shot.roll = 1 - out(math.min(u * 4, 1)), lerp(0.36, 1, v), lerp(-0.05, 0, v)
		shot.x, shot.y, shot.yaw = lerp(-0.6, 0, v), lerp(0.05, 0, v), lerp(-0.35, 0, v)
	end)
end

-- Every other card is sucked into the winner until it can't hold any more.
local function vortex(o: O)
	local loose = cards(o)
	o.strip.Visible = false
	for i, item in loose do
		o.also(function()
			o.wait(0.1 * i)
			o.play(0.75, function(u)
				local pull = u * u
				local a, r = math.atan2(0, item.x) + pull * 5, math.abs(item.x) * (1 - pull)
				item.card.Position = UDim2.fromScale(0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r * 1.4)
				item.card.Rotation = pull * 400
				item.card.Size = UDim2.fromScale(290 / 1600 * (1 - 0.85 * pull), 220 / 900 * (1 - 0.85 * pull))
			end)
			item.card:Destroy()
		end)
	end
	o.sound.play("Suck")
	o.play(1.3, function(u)
		o.card.Rotation = 5 * math.sin(u * 40) * u
		o.card.Scale.Scale = 1.17 + 0.25 * u
		o.card.Hot.BackgroundTransparency = 1 - 0.9 * u * u
	end)
	o.play(0.16, function(u) o.card.Scale.Scale = 1.42 * (1 - u * u) end) -- collapses...
	o.wait(0.1)
	o.hit(1.15) -- ...and bursts
	arrive(o, 1.3, Vector3.new(0, 0, -26), Vector3.new(0.4, 1, 0.2).Unit, 2)
end

---------------------------------------------------------------- Legendary and Mythic: the whole show

-- A duel at noon: three close-ups, then the gun turns to face you and fires.
local function highNoon(o: O)
	local shot = o.stage.shot
	o.sound.play("Noon")
	o.play(0.35, function(u)
		o.wheel.GroupTransparency, shot.dark = u, 0.9 * u
		o.veil(1 - u)
		o.bars(0.12 * out(u))
	end)
	o.stage.showGun(o.template)
	for _, cut in { { -0.95, -0.55, 0.3, 0.45 }, { -0.2, 0.15, 0.26, -0.5 }, { 1, 0.3, 0.3, 0.6 } } do -- grip, cylinder, muzzle
		o.flash(0.12)
		o.play(0.62, function(u)
			shot.x, shot.y, shot.zoom, shot.yaw = cut[1] + 0.16 * u, cut[2], cut[3] * (1 - 0.08 * u), cut[4] - 0.12 * u
		end)
	end
	o.flash(0.12)
	shot.x, shot.y = 0, 0.28
	shot.yaw, shot.pitch = 0.28, 0.14 -- straight on
	o.sound.play("Cock")
	o.play(0.95, function(u)
		shot.gun = CFrame.Angles(0, -math.pi / 2, 0)
		shot.zoom, shot.sun = lerp(0.7, 0.42, u * u), 1 + 0.15 * u
		shot.shake = 0.12 * u
	end)
	o.stage.fire((workspace.CurrentCamera :: Camera).CFrame.Position)
	o.wait(0.05)
	shot.sun = 0
	o.hit(1.5)
	o.play(1.4, function(u)
		local v, turn = back(math.min(u / 0.6, 1)), outSoft(u)
		shot.dark = 0.9 * (1 - out(math.min(u * 4, 1)))
		o.bars(0.12 * (1 - out(math.min(u * 2, 1))))
		shot.x, shot.y, shot.zoom = 0, 0.28 * (1 - v), lerp(0.42, 1, v)
		shot.yaw, shot.pitch = 0.28 * (1 - v), 0.14 * (1 - v)
		shot.gun = CFrame.Angles(0, -(math.pi / 2 + TAU * 2) * (1 - turn), 0)
	end)
end

-- The case turns into a slot machine. Three of a kind pays out in gold.
local function jackpot(o: O)
	o.strip.Visible, o.card.Visible, o.bullet.Visible = false, false, false
	local reels = {}
	for i = 1, 3 do
		local card = o.newCard(o.anySkin())
		card.AnchorPoint, card.Size, card.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(290 / 1600, 220 / 900), 5
		card.Position = UDim2.fromScale(0.5 + (i - 2) * 380 / 1600, 0.5)
		card.Parent = o.wheel
		reels[i] = { card = card, stop = 0.7 + 0.65 * i + (if i == 3 then 0.35 else 0), step = -1, done = false }
	end
	o.play(3.1, function(u)
		local t = u * 3.1
		for i, reel in reels do
			if reel.done then continue end
			local x = 0.5 + (i - 2) * 380 / 1600
			if t >= reel.stop then
				reel.done = true
				o.dress(reel.card, o.skin)
				reel.card.Position = UDim2.fromScale(x, 0.5)
				reel.card.Ring.Visible = true
				o.sound.play("Land", 0.9 + 0.12 * i)
				o.flash(0.15 + 0.1 * i)
				o.also(function() o.play(0.35, function(v) reel.card.Rotation = 7 * math.sin(v * 20) * (1 - v) ^ 2 end) end)
			else
				local pace = t * (if i == 3 and t > 2 then 9 else 15)
				local step = math.floor(pace)
				if step ~= reel.step then
					reel.step = step
					o.sound.tick()
					o.dress(reel.card, o.anySkin())
				end
				reel.card.Position = UDim2.fromScale(x, 0.5 + 0.02 * (pace % 1 - 0.5))
			end
		end
	end)
	o.play(0.35, function(u)
		for i, reel in reels do
			reel.card.Position = UDim2.fromScale(0.5 + (i - 2) * 380 / 1600 * (1 - u * u), 0.5)
			reel.card.Hot.BackgroundTransparency = 1 - u
		end
	end)
	o.hit(1.5)
	o.stage.rain(o.stage.COIN, 70)
	arrive(o, 1.6, Vector3.new(0, -4, -6), Vector3.yAxis, 3)
end

-- A fuse burns around the frame. You know what comes next.
local function dynamite(o: O)
	local L, T, W, H = 0.03, 292 / 900, 0.94, 316 / 900 -- the brass frame
	local per = 2 * (W * 16 + H * 9)
	local function along(u: number): (number, number)
		local d = (u * per + W * 8) % per -- starts at the bullet, top middle, clockwise
		if d < W * 16 then return L + d / 16, T end
		d -= W * 16
		if d < H * 9 then return L + W, T + d / 9 end
		d -= H * 9
		if d < W * 16 then return L + W - d / 16, T + H end
		return L, T + H - (d - W * 16) / 9
	end
	local sparks: { any } = {}
	o.sound.play("Fuse")
	o.play(1.9, function(u)
		local x, y = along(u ^ 1.25)
		for _ = 1, 4 do
			local bit = newFrame(o, if random:NextNumber() < 0.4 then Color3.new(1, 1, 1) else Color3.fromHex("ffb52e"), x, y, 0.008, 0.0142)
			bit.Rotation = random:NextInteger(0, 90)
			table.insert(sparks, { f = bit, x = x, y = y, vx = random:NextNumber(-0.09, 0.09), vy = random:NextNumber(-0.22, 0.05), at = os.clock() })
		end
		for i = #sparks, 1, -1 do
			local s = sparks[i]
			local t = os.clock() - s.at
			if t > 0.4 then
				s.f:Destroy()
				table.remove(sparks, i)
			else
				s.f.Position = UDim2.fromScale(s.x + s.vx * t, s.y + s.vy * t + 0.6 * t * t)
				s.f.BackgroundTransparency = t / 0.4
			end
		end
		local shake = 0.0035 * u ^ 3
		o.wheel.Position = UDim2.fromScale(0.5 + random:NextNumber(-shake, shake), 0.5 + random:NextNumber(-shake, shake))
		o.card.Hot.BackgroundTransparency = 1 - 0.9 * u ^ 4
	end)
	o.fx:ClearAllChildren()
	o.hit(1.6)
	o.stage.showGun(o.template)
	o.play(1.5, function(u) -- thrown past the camera, then back to its place
		local v = outSoft(u)
		local swing = math.sin(math.min(u * 1.25, 1) * math.pi)
		o.stage.shot.gun = CFrame.new(0.5 * swing * (1 - u), 0.15 * swing, 1.6 * swing * (1 - u) - 10 * (1 - math.min(u * 5, 1)))
			* CFrame.Angles(-TAU * 2 * (1 - v), TAU * (1 - v), 0)
	end)
	o.stage.shot.gun = CFrame.identity
end

local quick, epic, legendary = { strike, twirl, drop }, { sixShots, blackout, vortex }, { highNoon, jackpot, dynamite }
CaseOpenings.tiers = { Common = quick, Rare = quick, Epic = epic, Legendary = legendary, Mythic = legendary } :: { [string]: { (O) -> () } }

return CaseOpenings
