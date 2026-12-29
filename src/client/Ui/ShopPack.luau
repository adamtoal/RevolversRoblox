--!strict
-- The portal pack's card in the shop: a player fires the portal gun at another one, who is taken by the real death (DeathEffects "Portal").
-- It plays in the card's own ViewportFrame, which draws no beams or particles: the lightning and the blobs are parts here, and the goo
-- is flat pictures over it (a picture on a part comes out dark in there).
-- The camera is the one Assets/shop_portal_land.py rendered the background with, so both have the same ground.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Animations = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript) :: any
local ShopDeaths = require(script.Parent:WaitForChild("ShopDeaths") :: ModuleScript) :: any

local PLACE = Vector3.new(400, 3600, 400) -- on the ground under the camera; away from the shop's other deaths
local EYE = CFrame.new(PLACE + Vector3.yAxis * 4.2)
local FIELD_OF_VIEW = 26
local SHOOTER, VICTIM = PLACE + Vector3.new(0.75, 0, -9), PLACE + Vector3.new(11, 0, -21)
local CHEST = Vector3.new(0, 3.4, 0)
local AIM, FIRE_KICK, ARRIVE, REST = 1.1, 0.03, 0.1, 0.35 -- seconds: before the shot, until the goo leaves, until it lands, and after the portal shut
local SHOW = 4 -- the move the shooter shows the gun off with afterwards (Config/Animations.Inspect)
local FADE = 0.35

local GOO = "rbxassetid://126697162656402" -- the gun's own goo, see SkinFx.Portal; it repeats along its length
local CELLS, STRIPS, STREAM = 16, 32, 0.95 -- pieces the picture is cut in, pieces on the way (whole repeats), seconds
local BLOBS = 18
local BALL, GLASS = Vector3.new(0, 1.07455, -0.77712), 0.19 -- the dome, in the gun's space
local BOLTS, STEPS = 8, 4
local YELLOW, WHITE = Color3.fromRGB(255, 214, 10), Color3.new(1, 1, 1)

export type Film = { frame: any, world: WorldModel, sheet: Frame, from: Vector3, floor: Part, onHit: () -> (), thread: thread?, time: number, shotAt: number, gun: { any }, hand: any, grip: CFrame, muzzle: CFrame, strips: { any }, blobs: { any }, bolts: { any }, body: Model?, idle: any, fire: any, show: any }

local ShopPack = {}

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function newPart(world: Instance, color: Color3, shape: Enum.PartType): Part
	local part = Instance.new("Part")
	part.Shape, part.Anchored, part.Color, part.Material = shape, true, color, Enum.Material.Neon
	part.Size, part.CFrame, part.Parent = Vector3.one * 0.05, CFrame.new(PLACE - Vector3.yAxis * 200), world
	return part
end

local function face(from: Vector3, to: Vector3): CFrame
	return CFrame.lookAt(from, Vector3.new(to.X, from.Y, to.Z))
end

function ShopPack.film(frame: ViewportFrame, onHit: () -> ()): Film
	local floor = Instance.new("Part") -- DeathEffects looks for the ground in Workspace
	floor.Name, floor.Anchored, floor.Transparency, floor.CanTouch, floor.CastShadow = "ShopFloor", true, 1, false, false
	floor.Size, floor.Position = Vector3.new(90, 1, 90), PLACE - Vector3.yAxis * 0.5
	local world = Instance.new("WorldModel")
	world.Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView, camera.CFrame, camera.Parent = FIELD_OF_VIEW, EYE, frame
	frame.CurrentCamera = camera
	local sheet = Instance.new("Frame")
	sheet.Name, sheet.BackgroundTransparency, sheet.ZIndex, sheet.ClipsDescendants = "Goo", 1, frame.ZIndex, true
	sheet.Position, sheet.Size, sheet.Parent = frame.Position, frame.Size, frame.Parent
	return { frame = frame, world = world, sheet = sheet, from = Vector3.zero, floor = floor, onHit = onHit, thread = nil, time = 0, shotAt = -math.huge, gun = {}, hand = nil, grip = CFrame.identity, muzzle = CFrame.identity, strips = {}, blobs = {}, bolts = {}, body = nil, idle = nil, fire = nil, show = nil }
end

-- The gun is one solid thing in the hand; its own joints don't run in here.
local function buildShooter(film: Film)
	local assets = (ReplicatedStorage :: any).Assets
	local shooter = ShopDeaths.figure(assets.Characters.Sheriff, film.world, face(SHOOTER, VICTIM))
	local animator = shooter:FindFirstChildWhichIsA("Animator", true)
	local function track(id: string, priority: Enum.AnimationPriority): AnimationTrack
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local new = animator:LoadAnimation(animation)
		new.Priority = priority
		return new
	end
	local hold = track(Animations.Hold, Enum.AnimationPriority.Action)
	hold.Looped = true
	hold:Play(0)
	film.fire, film.show = track(Animations.Fire, Enum.AnimationPriority.Action3), track(Animations.Inspect[SHOW].Id, Enum.AnimationPriority.Action2)

	local gun = assets.Revolvers.Portal:Clone()
	local home = gun.Frame.CFrame
	film.hand, film.grip, film.muzzle = shooter.RightHand, shooter.RightHand.RightGripAttachment.CFrame * gun.Frame.Grip.CFrame:Inverse(), gun.Frame.Muzzle.CFrame
	for _, extra in assets.Effects.Skins.Portal:GetChildren() do -- the goo ball, the screen and the knob, which SkinFx adds in the world
		if extra:IsA("MeshPart") then
			local copy = extra:Clone()
			copy.CFrame, copy.Parent = home * (extra:GetAttribute("Rel") or CFrame.identity), gun
		end
	end
	for _, d in gun:GetDescendants() do
		if d:IsA("JointInstance") then d:Destroy() elseif d:IsA("BasePart") then
			d.Anchored = true
			table.insert(film.gun, { part = d, at = home:ToObjectSpace(d.CFrame), spins = d.Name == "Core" })
		end
	end
	gun.Parent = film.world
end

local function build(film: Film)
	buildShooter(film)
	for i = 1, STRIPS do
		local strip = Instance.new("ImageLabel")
		strip.BackgroundTransparency, strip.Image, strip.AnchorPoint, strip.Visible = 1, GOO, Vector2.new(0.5, 0.5), false
		strip.ImageRectSize, strip.ImageRectOffset = Vector2.new(256, 1024 / CELLS), Vector2.new(0, i % CELLS * 1024 / CELLS)
		strip.Parent = film.sheet
		film.strips[i] = strip
	end
	local ready = Instance.new("ImageLabel") -- Roblox only readies a picture that is on the screen; without this the first shot has no goo
	ready.BackgroundTransparency, ready.Image, ready.ImageTransparency, ready.Size, ready.Parent = 1, GOO, 0.99, UDim2.fromOffset(4, 4), film.sheet
	for i = 1, BLOBS do
		film.blobs[i] = { part = newPart(film.world, WHITE, Enum.PartType.Ball), along = 0.12 + 0.88 * ((i * 0.618) % 1), away = Vector3.new(math.sin(i * 5.1), math.sin(i * 3.7), math.cos(i * 4.3)) * 0.55, size = 0.07 + 0.17 * ((i * 0.37) % 1) ^ 2 }
	end
	for i = 1, BOLTS do
		local parts = {}
		for k = 1, STEPS do parts[k] = newPart(film.world, YELLOW, Enum.PartType.Block) end
		film.bolts[i] = { parts = parts, round = -1, spots = {} }
	end
end

-- The lightning in the dome: each bolt strikes out from the goo ball, holds and thins out, then strikes somewhere else.
local function stepBolts(film: Film, gun: CFrame)
	for i, bolt in film.bolts do
		local life = film.time * (0.65 + 0.03 * i) + i * 0.37
		local round, u = math.floor(life), life % 1
		if bolt.round ~= round then
			bolt.round = round
			local turn, up = (i + math.random() * 0.6) / BOLTS * math.pi * 2, if i % 2 == 0 then 0.21 else -0.23
			for k = 0, STEPS do
				local v = k / STEPS
				local a = turn + 0.5 * v + (if k % 2 == 0 then 0.24 else -0.24) * (if k == 0 then 0 else 1)
				local r = 0.05 + (GLASS - 0.06) * math.sin(math.min(v * 1.3, 1) * math.pi / 2) * (if up > 0 and v > 0.6 then 0.8 else 1)
				bolt.spots[k] = BALL + Vector3.new(math.cos(a) * r, up * (0.1 + 0.9 * v), math.sin(a) * r)
			end
		end
		local grown, power = u / 0.16 * STEPS, 1 - smooth((u - 0.6) / 0.38)
		for k, part in bolt.parts do
			local a, b = bolt.spots[k - 1], bolt.spots[k]
			local wide = 0.03 * power * (1.15 - 0.75 * k / STEPS) * math.clamp(grown - k + 1, 0, 1)
			part.Transparency = if wide > 0.002 then 0 else 1
			part.Size = Vector3.new(math.max(wide, 0.002), math.max(wide, 0.002), (b - a).Magnitude + wide * 0.6)
			part.CFrame = gun * CFrame.lookAt((a + b) / 2, b)
		end
	end
end

local function stepShot(film: Film, muzzle: Vector3)
	if film.time - film.shotAt > STREAM then film.from = muzzle end -- the gun kicks up, the goo doesn't
	local from = film.from
	local t = film.time - film.shotAt - FIRE_KICK
	local to = VICTIM + CHEST
	local span = to - from
	local length, way = span.Magnitude, span.Unit
	local on = t > 0 and t < STREAM
	local head, tail = math.clamp(t / ARRIVE, 0, 1), smooth((t - 0.32) / (STREAM - 0.36))
	local clear = smooth((t - 0.55) / 0.36)
	local function spot(k: number): Vector3
		local away = (from + span * k - EYE.Position).Unit
		local free = math.min(1, k * 5, (1 - k) * 4) -- both ends stay put
		return from + span * k + way:Cross(away).Unit * free * 0.16 * math.sin(k * length * 0.6 - t * 11)
	end
	-- The pieces of the goo travel along the way in their own order, so its pattern always joins up.
	local size = film.sheet.AbsoluteSize
	local tall = 2 * math.tan(math.rad(FIELD_OF_VIEW / 2))
	local function screen(at: Vector3): (Vector2, number)
		local out = EYE:PointToObjectSpace(at)
		local k = 1 / (tall * math.max(-out.Z, 0.1)) -- of the card's height, per stud
		return Vector2.new(0.5 * size.X + out.X * k * size.Y, (0.5 - out.Y * k) * size.Y), k * size.Y
	end
	local flow = t * 9 / length
	for i, strip in film.strips do
		local a = (i / STRIPS + flow) % 1
		local b = math.min(a + 1.3 / STRIPS, 1)
		local shown = on and a <= head and b > tail
		strip.Visible = shown
		if not shown then continue end
		local p, k = screen(spot(a))
		local q = screen(spot(b))
		local way2 = q - p
		local wide = (0.3 + 0.75 * math.min(1, a * 2.2)) * (1 + 0.1 * math.sin(a * length * 0.9 + t * 9)) * math.clamp((b - tail) * 7, 0.15, 1)
		strip.Position, strip.Size = UDim2.fromScale((p.X + q.X) / 2 / size.X, (p.Y + q.Y) / 2 / size.Y), UDim2.fromScale(wide * k / size.X, way2.Magnitude / size.Y)
		strip.Rotation, strip.ImageTransparency = math.deg(math.atan2(-way2.X, way2.Y)), clear
	end
	for _, blob in film.blobs do
		local u = t - ARRIVE * blob.along
		local size = if on and u > 0 then blob.size * (1 - smooth(u * 1.2)) else 0
		blob.part.Transparency = if size > 0.01 then 0 else 1
		blob.part.Size = Vector3.one * math.max(size, 0.02)
		blob.part.CFrame = CFrame.new(from + span * blob.along + blob.away * (0.5 + 1.4 * math.max(u, 0)) - Vector3.yAxis * 0.8 * math.max(u, 0) ^ 2)
	end
end

function ShopPack.step(film: Film, dt: number)
	if film.thread == nil or film.hand == nil then return end
	film.time += dt
	local gun = film.hand.CFrame * film.grip
	for _, piece in film.gun do
		piece.part.CFrame = gun * piece.at * (if piece.spins then CFrame.Angles(0.2 * math.sin(film.time * 0.8), film.time * 0.8, 0) else CFrame.identity)
	end
	stepBolts(film, gun)
	stepShot(film, (gun * film.muzzle).Position)
end

local function fadeIn(victim: Model)
	for u = 0, 1, 0.1 do
		for _, d in victim:GetDescendants() do if d:IsA("BasePart") or d:IsA("Decal") then (d :: any).LocalTransparencyModifier = 1 - u end end
		task.wait(FADE / 10)
	end
end

local function dieOnce(film: Film, victim: Model)
	local effects = (ReplicatedStorage :: any).Assets.Effects.DeathEffects
	local before = {}
	for _, other in Workspace:GetChildren() do before[other] = true end
	local body = require(effects).play(victim, SHOOTER, "Portal")
	victim:Destroy()
	if body == nil then return end
	film.body, body.Parent = body, film.world
	for _, prop in Workspace:GetChildren() do -- the portal lies beside the body; it has to come along
		if prop.Name == "DeathProps" and not before[prop] then prop.Parent = film.world end
	end
end

function ShopPack.play(film: Film)
	if film.thread then return end
	film.floor.Parent = Workspace
	if film.hand == nil then build(film) end -- the first time the card is seen
	local life = (require((ReplicatedStorage :: any).Assets.Effects.DeathEffects.Portal) :: any).life :: number
	film.thread = task.spawn(function()
		while true do
			local victim = ShopDeaths.figure((ReplicatedStorage :: any).Assets.Characters.Cowboy, film.world, face(VICTIM, SHOOTER))
			fadeIn(victim)
			task.wait(AIM)
			film.shotAt = film.time
			film.fire:Play(0)
			task.wait(FIRE_KICK + ARRIVE)
			film.onHit()
			dieOnce(film, victim)
			task.wait(life + REST)
			film.show:Play(0.15)
			task.wait(Animations.Inspect[SHOW].Length)
		end
	end)
end

function ShopPack.stop(film: Film)
	if film.thread == nil then return end
	task.cancel(film.thread)
	film.thread, film.shotAt = nil, -math.huge
	for _, strip in film.strips do strip.Visible = false end
	film.fire:Stop(0)
	film.show:Stop(0)
	for _, child in film.world:GetChildren() do
		if child.Name == "Death" or child.Name == "Cowboy" or child.Name == "DeathProps" then child:Destroy() end
	end
	film.floor.Parent = nil
end

return ShopPack
