--!strict
-- The 3D half of opening a case: the real revolver on a small client-only stage far above the map, with light rays,
-- sparks, a target and a camera the openings can move (CaseOpenings). The gun's own moving parts and shots are the
-- same ones as in a match (Assets.Effects). Same idea as the Loadout menu's preview.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Combat = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript) :: any

local CaseBox = require(script.Parent:WaitForChild("CaseBox") :: ModuleScript) :: any

local STAGE = Vector3.new(0, 3600, 0) -- middle of the gun
local FIELD_OF_VIEW = 40
local BACKDROP_DISTANCE = 60
local RAY_DISTANCE = 46 -- from the camera; behind the gun
local RAYS = 14
local FIT = Vector2.new(2.9, 2) -- studs that must stay visible around the gun
local CASE_FIT = Vector2.new(6.2, 5.2) -- the same for a case in the menu
local GUN_CENTRE = Vector3.new(0, 0.22, -0.85) -- middle of a revolver, from its Frame
local VIEW = Vector2.new(-0.28, -0.14) -- resting yaw and pitch
local TILT = 1.2 -- how far it can be tilted
local TARGET = Vector3.new(4.4, 0.3, 0) -- where the target stands, from the gun's middle (the barrel points to +X)

local CaseStage = {}
CaseStage.COIN = "rbxassetid://128669986992409"

-- What the openings animate. Everything at its default is the resting view.
type Shot = { yaw: number, pitch: number, roll: number, zoom: number, x: number, y: number, gun: CFrame, shake: number, dark: number, rays: number, glow: number, sun: number }
local function resting(): Shot
	return { yaw = 0, pitch = 0, roll = 0, zoom = 1, x = 0, y = 0, gun = CFrame.identity, shake = 0, dark = 0, rays = 0, glow = 0, sun = 0 }
end
CaseStage.shot = resting()
CaseStage.yaw, CaseStage.pitch, CaseStage.spin = 0, 0, 0 -- the player's own turning
CaseStage.screenWidth = 0 -- pixels, of the screen inside the case
CaseStage.browse = false -- the case is on show in the menu, to be turned like a gun
CaseStage.free = false -- the player may turn it, and it sways by itself

local folder: Folder, backdrop: BasePart, backdropGui: any, plane: Part, sun: any, grade: ColorCorrectionEffect
local rays: { { beam: Beam, tip: Attachment } } = {}
local effects: any
local gun: Model? = nil
local target: Model? = nil
local base = CFrame.identity
local wash = Color3.new(1, 1, 1)
local firedAt, shots, touchedAt, clock = -math.huge, 0, 0, 0

function CaseStage.touch()
	touchedAt = clock
end

local function gunFrame(): CFrame
	local t = os.clock() - firedAt
	local kick = if t < 0.05 then t / 0.05 elseif t < 0.4 then (1 - (t - 0.05) / 0.35) ^ 2 else 0
	return CFrame.new(STAGE) * base * CaseStage.shot.gun * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(-GUN_CENTRE)
		* CFrame.new(0, 0, 0.12 * kick) * CFrame.Angles(math.rad(13) * kick, 0, 0)
end

function CaseStage.showGun(template: Model)
	local copy = template:Clone()
	copy.Name = "Revolver"
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then d.CanCollide, d.CanQuery, d.CanTouch = false, false, false end
	end
	(copy.PrimaryPart :: BasePart).Anchored = true
	gun, firedAt, shots = copy, -math.huge, 0
	copy:PivotTo(gunFrame())
	copy.Parent = folder
end

-- Fires the skin's real shot, at a world position or straight along the barrel. onTarget: draw the hit on the target,
-- as big as a hit on a player.
function CaseStage.fire(at: Vector3?, onTarget: boolean?)
	local model = gun
	if model == nil then return end
	local frame = model:FindFirstChild("Frame") :: any
	firedAt = os.clock()
	shots += 1
	local from = frame.Muzzle.WorldPosition
	local to = at or from + frame.CFrame.LookVector * 40
	require(effects.ShotEffects :: ModuleScript).play(frame.Muzzle, to, if onTarget then (from - to).Unit else nil, if onTarget and target then target.PrimaryPart else nil)
	local hammer, cylinder = frame:FindFirstChild("Hammer") :: Motor6D?, (model :: any).Crane:FindFirstChild("Cylinder") :: Motor6D?
	local info = TweenInfo.new(Combat.FireCooldown * 0.6)
	if hammer then
		local rest = hammer:GetAttribute("Rest") or hammer.C0
		hammer:SetAttribute("Rest", rest)
		hammer.C0 = rest * CFrame.Angles(math.rad(-25), 0, 0)
		TweenService:Create(hammer, info, { C0 = rest }):Play()
	end
	if cylinder then
		local rest = cylinder:GetAttribute("Rest") or cylinder.C0
		cylinder:SetAttribute("Rest", rest)
		cylinder.C0 = rest * CFrame.Angles(0, 0, math.rad(60 * (shots - 1)))
		TweenService:Create(cylinder, info, { C0 = rest * CFrame.Angles(0, 0, math.rad(60 * shots)) }):Play()
	end
end

function CaseStage.canFire(): boolean
	return gun ~= nil and os.clock() - firedAt >= Combat.FireCooldown
end

-- A shot's sound on its own, for a bullet drawn on screen.
function CaseStage.bang()
	require(effects.ShotSounds :: ModuleScript).play((Workspace.CurrentCamera :: Camera).CFrame.Position)
end

-- A shooting target in front of the barrel. pose: 0 hidden, 1 up. knock: how far a hit has tipped it.
function CaseStage.poseTarget(pose: number, knock: number)
	if pose <= 0 then
		if target then target.Parent = nil end
		return
	end
	local model = target
	if model == nil then
		local new = Instance.new("Model")
		for i, look in { { 1.5, "7a3f17" }, { 1.32, "fff4e0" }, { 0.96, "d8342c" }, { 0.6, "fff4e0" }, { 0.26, "d8342c" } } do
			local disc = Instance.new("Part")
			disc.Shape, disc.Material, disc.Color = Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, Color3.fromHex(look[2] :: string)
			disc.Size = Vector3.new(0.12 + 0.03 * i, look[1] :: number, look[1] :: number)
			disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch = true, false, false, false
			disc.CFrame = CFrame.new(-0.01 * i, 0, 0)
			disc.Parent = new
			if i == 1 then new.PrimaryPart = disc end
		end
		local body = Instance.new("Humanoid") -- makes the shot treat it like a player
		body.EvaluateStateMachine, body.DisplayDistanceType = false, Enum.HumanoidDisplayDistanceType.None
		body.HealthDisplayType, body.RequiresNeck, body.BreakJointsOnDeath = Enum.HumanoidHealthDisplayType.AlwaysOff, false, false
		body.Parent = new
		target, model = new, new
	end
	(model :: Model):PivotTo(CFrame.new(STAGE) * base * CFrame.new(TARGET) * CFrame.new(0, -3.4 * (1 - pose), 0) * CFrame.Angles(0, 0.5, 0) * CFrame.new(0, -0.9, 0) * CFrame.Angles(0, 0, -1.1 * knock) * CFrame.new(0, 0.9, 0));
	(model :: Model).Parent = folder
end

function CaseStage.targetPosition(): Vector3
	return (CFrame.new(STAGE) * base * CFrame.new(TARGET)).Position
end

-- Sparks thrown out from the middle of the stage. power: about 1.
function CaseStage.burst(color: Color3, power: number)
	local at = Instance.new("Attachment")
	at.Parent = Workspace.Terrain
	at.WorldPosition = STAGE
	local function emit(count: number, size: number, speed: number, life: number, texture: string, tint: ColorSequence, gravity: number, squash: number)
		local e = Instance.new("ParticleEmitter")
		e.Enabled, e.Texture, e.Color, e.LightEmission, e.LightInfluence = false, texture, tint, 1, 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(0.6, size * 0.7), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(life * 0.4, life), NumberRange.new(speed * 0.25, speed), Vector2.new(180, 180)
		e.Drag, e.Acceleration, e.Rotation = 3.2, Vector3.new(0, -gravity, 0), NumberRange.new(0, 360)
		if squash > 0 then
			e.Orientation, e.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(squash)
			e.Rotation = NumberRange.new(0)
		end
		e.Parent = at
		e:Emit(math.round(count * power))
	end
	local spark = "rbxasset://textures/particles/sparkles_main.dds"
	emit(70, 0.13, 17 * power, 0.9, spark, ColorSequence.new(Color3.new(1, 1, 1), color), 5, 2)
	emit(40, 0.24, 9 * power, 1.5, spark, ColorSequence.new(color), 3, 0)
	task.delay(2, at.Destroy, at)
end

-- Coins (or any picture) tumbling down around the gun.
function CaseStage.rain(texture: string, count: number)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 1
	part.Size = Vector3.new(9, 0.2, 5)
	part.CFrame = CFrame.new(STAGE) * base * CFrame.new(0, 2.3, -1)
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.LightInfluence, e.EmissionDirection = texture, 0.2, Enum.NormalId.Bottom
	e.Size, e.Lifetime, e.Speed = NumberSequence.new(0.26), NumberRange.new(1.6, 2.2), NumberRange.new(1, 3)
	e.Acceleration, e.Rotation, e.RotSpeed = Vector3.new(0, -6, 0), NumberRange.new(0, 360), NumberRange.new(-240, 240)
	e.Rate = count / 1.4
	e.Parent = part
	part.Parent = folder
	task.delay(1.4, function() e.Enabled = false end)
	task.delay(4, part.Destroy, part)
end

-- light: the rays' colour near the gun; deep: far from it, washed over the backdrop.
function CaseStage.setColor(light: Color3, deep: Color3)
	wash = deep
	for _, ray in rays do ray.beam.Color = ColorSequence.new(light, deep) end
end

-- Once a frame while the case screen is open. `area`: the GuiObject the gun should fill, inside `menu`.
function CaseStage.step(dt: number, menu: any, area: GuiObject)
	local camera = Workspace.CurrentCamera
	if camera == nil then return end
	clock += dt
	local shot, still = CaseStage.shot, GuiService.ReducedMotionEnabled
	CaseStage.spin *= math.exp(-4 * dt)
	CaseStage.yaw += CaseStage.spin * dt
	CaseStage.pitch = math.clamp(CaseStage.pitch, -TILT - VIEW.Y, TILT - VIEW.Y)
	local rest = if CaseStage.free then math.clamp((clock - touchedAt - 1) / 2, 0, 1) else 0
	local sway = math.sin((clock - touchedAt) * 0.8) * 0.22 * rest

	local view = camera.ViewportSize
	local size, middle = area.AbsoluteSize, area.AbsolutePosition + area.AbsoluteSize / 2 - menu.AbsolutePosition + (view - menu.AbsoluteSize) / 2 -- the view leaves out a phone's notch, the menu doesn't
	local tan = math.tan(math.rad(FIELD_OF_VIEW / 2))
	local fit = if CaseStage.browse then CASE_FIT else FIT
	local distance = math.max(fit.X / (size.X / view.Y), fit.Y / (size.Y / view.Y)) / (2 * tan) * shot.zoom
	local studs = 2 * distance * tan / view.Y -- per pixel
	-- Close-ups are framed around the middle of the screen, the resting view around the area.
	local settle = math.clamp((shot.zoom - 0.5) * 2, 0, 1)
	local offset = Vector3.new((middle.X - view.X / 2) * studs * settle, (view.Y / 2 - middle.Y) * studs * settle, -distance)
	local shake = if still then 0 else shot.shake * distance * 0.02
	local orbit = CFrame.new(STAGE) * base * CFrame.new(shot.x, shot.y, 0)
		* CFrame.Angles(0, VIEW.X + CaseStage.yaw + shot.yaw + sway, 0) * CFrame.Angles(VIEW.Y + CaseStage.pitch + shot.pitch, 0, 0)
	local cameraCFrame = orbit * CFrame.new(-offset) * CFrame.new(math.sin(clock * 91) * shake, math.cos(clock * 77) * shake, 0) * CFrame.Angles(0, 0, shot.roll)
	if CaseBox.shown() and CaseStage.browse then
		CaseBox.step(clock, CFrame.new(STAGE) * base * CFrame.new(0, -0.4, 0) * CFrame.Angles(0, math.pi, 0))
	elseif CaseBox.shown() then -- the case has the stage; the gun isn't out yet
		local place = CFrame.new(STAGE) * base * CFrame.Angles(0, math.pi, 0)
		CaseBox.step(clock, place)
		local from, width = CaseBox.camera(clock, view, menu.Canvas.AbsoluteSize.Y, tan, not still)
		local jolt = if still then 0 else shot.shake * 0.12
		cameraCFrame = place * from * CFrame.new(math.sin(clock * 91) * jolt, math.cos(clock * 77) * jolt, 0)
		middle, CaseStage.screenWidth = view / 2, width
	end
	camera.CameraType, camera.FieldOfView = Enum.CameraType.Scriptable, FIELD_OF_VIEW
	camera.CFrame, camera.Focus = cameraCFrame, CFrame.new(STAGE)

	local tall = 2 * BACKDROP_DISTANCE * tan * math.max(1, menu.AbsoluteSize.X / view.Y * 9 / 16) * 1.15
	backdrop.Size = Vector3.new(tall * 16 / 9, tall, 0.1)
	backdrop.CFrame = cameraCFrame * CFrame.new(0, 0, -BACKDROP_DISTANCE) * CFrame.Angles(0, math.pi, 0)
	local lit = 0.62 * (1 - shot.dark)
	backdropGui.Image.ImageColor3 = Color3.new(lit, lit, lit):Lerp(wash, 0.85 * math.clamp(shot.glow, 0, 1) * (1 - shot.dark))
	grade.Enabled = shot.dark > 0.01
	grade.Brightness, grade.Contrast, grade.Saturation = -0.06 * shot.dark, 0.3 * shot.dark, 0.2 * shot.dark

	-- Rays and glow sit on a plane behind the gun and always face the camera.
	local far = 2 * RAY_DISTANCE * tan / view.Y
	plane.CFrame = cameraCFrame * CFrame.new((middle.X - view.X / 2) * far, (view.Y / 2 - middle.Y) * far, -RAY_DISTANCE)
	for i, ray in rays do
		local a = (i / RAYS) * math.pi * 2 + (if still then 0 else clock * 0.1)
		ray.tip.Position = Vector3.new(math.cos(a), math.sin(a), 0) * 34
		ray.beam.Enabled = shot.rays > 0.01
		local seen = 1 - math.clamp(shot.rays, 0, 1) * (if i % 2 == 0 then 0.55 else 0.8)
		ray.beam.Transparency = NumberSequence.new(seen, 1)
	end
	sun.Enabled = shot.sun > 0.01
	sun.Size = UDim2.fromScale(24 * shot.sun, 24 * shot.sun)

	if gun then gun:PivotTo(gunFrame()) end
end

function CaseStage.showCase(name: string): boolean
	return CaseBox.show(name, folder, backdropGui.Image.Image)
end

-- Its picture has arrived (or never will).
function CaseStage.caseReady(): boolean
	local status = ContentProvider:GetAssetFetchStatus(CaseBox.texture())
	return status == Enum.AssetFetchStatus.Success or status == Enum.AssetFetchStatus.Failure
end

-- Empty stage, resting view.
function CaseStage.clear()
	CaseBox.hide()
	folder:ClearAllChildren()
	gun, target = nil, nil
	CaseStage.shot = resting()
	CaseStage.yaw, CaseStage.pitch, CaseStage.spin, CaseStage.free = 0, 0, 0, false
	CaseStage.browse = false
	touchedAt = clock
end

function CaseStage.setOpen(open: boolean)
	CaseStage.clear()
	backdrop.Parent = if open then Workspace else nil
	plane.Parent = if open then Workspace else nil
	backdropGui.Enabled = open
	sun.Enabled, grade.Enabled = false, false
	grade.Parent = if open then Workspace.CurrentCamera else nil
end

function CaseStage.build(gui: any)
	effects = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Effects")
	folder = Instance.new("Folder")
	folder.Name = "CaseStage"
	folder.Parent = Workspace
	local toSun = Lighting:GetSunDirection() * Vector3.new(1, 0, 1)
	base = if toSun.Magnitude > 0.05 then CFrame.lookAlong(Vector3.zero, -toSun.Unit) else CFrame.identity

	local function sheet(name: string): Part
		local part = Instance.new("Part")
		part.Name, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = name, true, false, false, false, false
		return part
	end
	backdrop = sheet("CaseBackdrop")
	backdropGui = gui.Templates.Backdrop:Clone()
	backdropGui.Image.BackgroundColor3 = Color3.fromHex("3a2416") -- until the picture has loaded
	backdropGui.Name, backdropGui.Adornee, backdropGui.Enabled = "CaseBackdrop", backdrop, false
	backdropGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local eye = Instance.new("Attachment")
	eye.Position = Vector3.new(0, 0, -BACKDROP_DISTANCE)
	eye.Parent = backdrop
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Shadows = 40, 0.6, false
	light.Parent = eye

	plane = sheet("CaseRays")
	plane.Transparency, plane.Size = 1, Vector3.one
	local centre = Instance.new("Attachment")
	centre.Parent = plane
	for _ = 1, RAYS do
		local tip = Instance.new("Attachment")
		tip.Parent = plane
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1, beam.FaceCamera = centre, tip, true
		beam.Width0, beam.Width1, beam.Segments = 0.3, 7.5, 1
		beam.LightEmission, beam.LightInfluence, beam.Enabled = 0.6, 0, false
		beam.Parent = plane
		table.insert(rays, { beam = beam, tip = tip })
	end
	-- A low sun: a bright disc with soft edges.
	sun = Instance.new("BillboardGui")
	sun.Name, sun.Adornee, sun.LightInfluence, sun.Enabled, sun.ResetOnSpawn = "CaseSun", centre, 0, false, false
	for i, look in { { 1, 0.9 }, { 0.86, 0.82 }, { 0.72, 0.7 }, { 0.58, 0 } } do
		local disc, round = Instance.new("Frame"), Instance.new("UICorner")
		disc.AnchorPoint, disc.Position, disc.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(look[1], look[1])
		disc.BackgroundColor3, disc.BackgroundTransparency, disc.ZIndex = Color3.fromHex(if i == 4 then "ffb84a" else "ff7a1e"), look[2], i
		round.CornerRadius, round.Parent = UDim.new(0.5, 0), disc
		disc.Parent = sun
	end
	sun.Parent = Players.LocalPlayer.PlayerGui

	-- Particle pictures only load once an emitter in the world uses them, so one coin falls far away now.
	local coin = Instance.new("ParticleEmitter")
	coin.Texture, coin.Rate, coin.Lifetime = CaseStage.COIN, 2, NumberRange.new(1)
	coin.Parent = plane
	task.spawn(function()
		ContentProvider:PreloadAsync({ coin })
		coin.Enabled = false
	end)

	-- A case's picture also only loads once the case is in the world: one of each waits behind the backdrop.
	local waiting = Instance.new("Folder")
	waiting.Name = "CasesWaiting"
	for _, case in (ReplicatedStorage :: any).Assets.Cases:GetChildren() do
		local copy = case:Clone()
		copy:PivotTo(CFrame.new(STAGE + Vector3.new(0, 200, 0)))
		copy.Parent = waiting
	end
	waiting.Parent = Workspace

	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "CaseGrade"
end

return CaseStage
