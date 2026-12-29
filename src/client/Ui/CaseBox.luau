--!strict
-- The case itself (ReplicatedStorage.Assets.Cases, made in Blender): it drops in, its clasps flip, the front falls open
-- and the inside turns out to be a screen the camera pushes into. CaseStage owns the stage and the camera,
-- CaseController owns the timing: both only touch CaseBox.pose. The light is the case's own colour, never the reward's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaseBox = {}

local SCREEN = Vector2.new(4.24, 2.64) -- studs; its edges are tucked behind the frame of the back half
local SCREEN_Z = 0.31 -- its face, from the case's middle
local FIT = Vector2.new(7.4, 5.9) -- studs in view while the case is on show
local DOCK = 1.043 -- the screen's height next to the wheel's, once the camera is there
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local LIGHT: { [string]: { Color3 } } = { -- light, deep, sparkles
	Outlaw = { Color3.fromHex("ffd98a"), Color3.fromHex("c8741c"), Color3.fromHex("ffe9a0") },
	HighRoller = { Color3.fromHex("ffdf7a"), Color3.fromHex("a81c2c"), Color3.fromHex("ffe27a") },
	Hellfire = { Color3.fromHex("ff9a3a"), Color3.fromHex("c22a08"), Color3.fromHex("ffb040") },
	Frostbite = { Color3.fromHex("b4f2ff"), Color3.fromHex("1f7fd8"), Color3.fromHex("dcfaff") },
	Mirage = { Color3.fromHex("ffa8f4"), Color3.fromHex("8a3be0"), Color3.fromHex("ffffff") },
	Mythic = { Color3.fromHex("ffd2f8"), Color3.fromHex("5a28c0"), Color3.fromHex("ffffff") },
}

-- Everything the controller animates. height: studs above its place. open, dive, through: 0..1.
type Pose = { height: number, tilt: number, open: number, rattle: number, glare: number, lit: number, dive: number, through: number }
local function shut(): Pose
	return { height = 0, tilt = 0, open = 0, rattle = 0, glare = 1, lit = 0.28, dive = 0, through = 0 }
end
CaseBox.pose = shut()

type Piece = { part: BasePart, group: string, home: CFrame, hinge: Vector3, color: Color3 }
local model: Model? = nil
local look = ""
local pieces: { Piece } = {}
local extras: { (number, CFrame) -> () } = {}
local emitters: { ParticleEmitter } = {}
local loose: { BasePart } = {} -- what flies around the case; gone once the camera goes in
local dust: ParticleEmitter? = nil
local picture: ImageLabel? = nil
local glare: Frame? = nil
local surface: SurfaceGui? = nil

local LID = { Front = true, Emblem = true, Rays = true, Gem = true }

function CaseBox.shown(): boolean
	return model ~= nil
end

function CaseBox.colors(): { Color3 }
	return LIGHT[look] or LIGHT.Outlaw
end

function CaseBox.texture(): string
	return (pieces[1].part :: MeshPart).TextureID
end

function CaseBox.hide()
	if model then model:Destroy() end
	model, dust, picture, glare = nil, nil, nil, nil
	table.clear(pieces)
	table.clear(extras)
	table.clear(emitters)
	table.clear(loose)
	CaseBox.pose = shut()
end

local function still(part: BasePart)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
end

-- Sparkles and dust live on an invisible part that moves with the case.
local function emitter(on: BasePart, texture: string, colors: ColorSequence, size: number, life: number, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.Rate, e.LightEmission, e.LightInfluence = texture, colors, rate, 1, 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime, e.Speed, e.Rotation = NumberRange.new(life * 0.6, life), NumberRange.new(0), NumberRange.new(0, 90)
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = on
	table.insert(emitters, e)
	return e
end

local function turning(group: string, turn: (number) -> CFrame)
	extras[#extras + 1] = function(t: number, _: CFrame)
		for _, piece in pieces do
			if piece.group == group then piece.part:SetAttribute("Turn", turn(t)) end
		end
	end
end

-- Small solid things that drift past the case and start again: snow, embers.
local function drifting(count: number, make: () -> BasePart, rise: number, sway: number, seconds: number, spin: number)
	local random = Random.new()
	for i = 1, count do
		local part = make()
		still(part)
		part.Parent = model
		table.insert(loose, part)
		local full = part.Size * random:NextNumber(0.6, 1.2)
		local x, z = random:NextNumber(-3.2, 3.2), random:NextNumber(-1.6, 0.9)
		local offset, pace = i / count, random:NextNumber(0.8, 1.2)
		extras[#extras + 1] = function(t: number, origin: CFrame)
			local u = (t / seconds * pace + offset) % 1
			part.Size = full * math.max(0.01, math.sin(math.pi * u) ^ 0.5)
			part.CFrame = origin * CFrame.new(x + sway * math.sin((u + offset) * 6.28), rise * (u - 0.5), z)
				* CFrame.Angles(0, math.sin(t * spin + i) * 0.7, t * spin + i)
		end
	end
end

local dress: { [string]: (BasePart) -> () } = {
	Outlaw = function(air: BasePart)
		local e = emitter(air, SPARK, ColorSequence.new(Color3.fromHex("e8b878")), 0.09, 4, 9) -- dust in the sun
		e.Speed, e.EmissionDirection = NumberRange.new(0.1, 0.3), Enum.NormalId.Top
		turning("Emblem", function(t)
			local u = math.clamp((t % 4 - 1.1) / 1.1, 0, 1)
			return CFrame.Angles(0, 0, math.pi * 2 * u * u * (3 - 2 * u))
		end)
	end,
	HighRoller = function(_: BasePart)
		local cards = (ReplicatedStorage :: any).Assets.Effects.Skins.HighRoller
		for i = 0, 6 do
			local card = cards["Card" .. i % 5 + 1]:Clone() :: BasePart
			still(card)
			card.Size *= 3.4
			card:SetAttribute("Full", card.Size)
			card.Parent = model
			table.insert(loose, card)
			extras[#extras + 1] = function(t: number, origin: CFrame)
				local a = t * 1.1 + i / 7 * math.pi * 2
				card.CFrame = origin * CFrame.Angles(0, 0, 0.23) * CFrame.new(3.15 * math.cos(a), 0.2 * math.sin(a * 2 + i), 2 * math.sin(a))
					* CFrame.Angles(0.2 * math.sin(a + i), math.pi / 2 + t * 1.4 + i, 0)
			end
		end
		turning("Dice1", function(t) return CFrame.Angles(0, 0, 0.3 * math.sin(t * 3)) end)
		turning("Dice2", function(t) return CFrame.Angles(0, 0, 0.3 * math.sin(t * 3 + 1.1)) end)
	end,
	Hellfire = function(_: BasePart)
		for i, name in { "FlameA", "FlameB", "FlameC" } do
			extras[#extras + 1] = function(t: number)
				for _, piece in pieces do
					if piece.group == name then
						local tall = 1.15 + 0.2 * math.sin(t * 13 + i * 1.9) + 0.12 * math.sin(t * 23 + i)
						piece.part:SetAttribute("Tall", tall)
						piece.part:SetAttribute("Turn", CFrame.new(0.05 * math.sin(t * 10 + i * 1.3), 0, 0))
					end
				end
			end
		end
		extras[#extras + 1] = function(t: number)
			local v = 0.8 + 0.2 * math.sin(t * 4)
			for _, piece in pieces do
				if piece.part.Material == Enum.Material.Neon and piece.group:sub(1, 5) ~= "Flame" then
					piece.part.Color = Color3.new(piece.color.R * v, piece.color.G * v, piece.color.B * v)
				end
			end
		end
		local n = 0
		drifting(16, function()
			local ember = Instance.new("Part")
			n += 1
			ember.Material, ember.Color, ember.Size = Enum.Material.Neon, Color3.fromHex(if n % 2 == 0 then "ff7a18" else "ffc84a"), Vector3.new(0.07, 0.07, 0.07)
			return ember
		end, 5.4, 0.3, 3, 3)
	end,
	Frostbite = function(_: BasePart)
		local flake: BasePart
		for _, piece in pieces do
			if piece.part.Name == "Emblem" then flake = piece.part end
		end
		drifting(16, function()
			local copy = flake:Clone()
			copy.Size = flake.Size * 0.13
			copy:SetAttribute("Full", nil)
			return copy
		end, -5.6, 0.35, 5, 1)
		turning("Emblem", function(t) return CFrame.Angles(0, 0, t * 0.35) end)
	end,
	Mirage = function(air: BasePart)
		local e = emitter(air, SPARK, ColorSequence.new(Color3.fromHex("ff8df2"), Color3.fromHex("8df0ff")), 0.22, 2, 14)
		e.Speed, e.EmissionDirection = NumberRange.new(0.1, 0.4), Enum.NormalId.Top
		local tiltA, tiltB = CFrame.Angles(0.28, 0, 0.24), CFrame.Angles(-0.21, 0, -0.31)
		turning("Ring1", function(t) return tiltA * CFrame.Angles(0, t * 1.3, 0) * tiltA:Inverse() end)
		turning("Ring2", function(t) return tiltB * CFrame.Angles(0, -t * 1.3, 0) * tiltB:Inverse() end)
		turning("Gem", function(t) return CFrame.new(0, 0, -0.05 * math.sin(t * 3)) end)
	end,
	Mythic = function(air: BasePart)
		local e = emitter(air, SPARK, ColorSequence.new(Color3.fromHex("ffd0f8"), Color3.fromHex("a8f4ff")), 0.2, 2.4, 10)
		e.Speed, e.EmissionDirection = NumberRange.new(0.1, 0.4), Enum.NormalId.Top
		for i, piece in pieces do -- the crystals float; as it opens they are pulled in and then thrown out
			if piece.group:sub(1, 5) ~= "Shard" then continue end
			table.insert(loose, piece.part)
			turning(piece.group, function(t)
				local open = math.clamp(CaseBox.pose.open, 0, 1)
				local pull, out = math.min(open / 0.3, 1), math.max(0, open - 0.3) / 0.7
				local far = 1 - 0.14 * pull * pull * (3 - 2 * pull) + 1.5 * (1 - (1 - out) ^ 3)
				return CFrame.new(piece.hinge * (far - 1) + Vector3.new(0.06 * math.sin(t * 0.9 + i * 1.7), 0.13 * math.sin(t * 1.3 + i * 2.4), 0))
					* CFrame.Angles(0.35 * math.sin(t * 0.8 + i), t * 0.9 + i + open * 5, 0.2 * math.sin(t * 1.1 + i * 2))
			end)
		end
		turning("Emblem", function()
			local u = math.clamp(CaseBox.pose.open / 0.5, 0, 1)
			return CFrame.Angles(0, 0, math.pi * u * u * (3 - 2 * u))
		end)
		extras[#extras + 1] = function(t: number)
			local open = math.clamp(CaseBox.pose.open * 2, 0, 1)
			for i, piece in pieces do
				local skin = piece.part:FindFirstChildOfClass("SurfaceAppearance")
				if skin then skin.EmissiveStrength = 1.25 + 0.3 * math.sin(t * 2.2 + i * 0.7) + 0.9 * open end
				for _, flow in piece.part:GetChildren() do
					if flow:IsA("Texture") then flow.OffsetStudsU, flow.OffsetStudsV = t * 0.22, t * 0.12 end
				end
			end
		end
	end,
}

-- False when there is no such case model; the wheel then opens without one.
function CaseBox.show(name: string, parent: Instance, backdrop: string): boolean
	CaseBox.hide()
	local folder = (ReplicatedStorage :: any).Assets:FindFirstChild("Cases")
	local template = folder and folder:FindFirstChild(name)
	if template == nil then return false end
	local copy = template:Clone() :: Model
	model, look = copy, name
	for _, part in copy:GetChildren() do
		if part:IsA("MeshPart") then
			still(part)
			table.insert(pieces, if part.Name == "Back" then 1 else #pieces + 1, {
				part = part, group = part:GetAttribute("Group") :: string, home = CFrame.new(part:GetAttribute("At") :: Vector3),
				hinge = part:GetAttribute("Hinge") :: Vector3, color = part.Color,
			})
			part:SetAttribute("Full", part.Size)
		end
	end

	local screen = Instance.new("Part")
	screen.Name, screen.Size, screen.Color = "Screen", Vector3.new(SCREEN.X, SCREEN.Y, 0.02), Color3.new(0, 0, 0)
	still(screen)
	local front = Instance.new("SurfaceGui")
	front.Face, front.SizingMode, front.PixelsPerStud, front.LightInfluence = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 200, 0
	local image, shine = Instance.new("ImageLabel"), Instance.new("Frame")
	image.Size, image.Image, image.ScaleType, image.BorderSizePixel = UDim2.fromScale(1, 1), backdrop, Enum.ScaleType.Crop, 0
	image.BackgroundColor3 = Color3.fromHex("1c120c")
	shine.Size, shine.BorderSizePixel, shine.BackgroundColor3 = UDim2.fromScale(1, 1), 0, CaseBox.colors()[1]:Lerp(Color3.new(1, 1, 1), 0.15)
	image.Parent, shine.Parent, front.Parent = front, front, screen
	picture, glare, surface = image, shine, front
	table.insert(pieces, { part = screen, group = "Back", home = CFrame.new(0, 0, SCREEN_Z), hinge = Vector3.zero, color = screen.Color })

	local air = Instance.new("Part")
	air.Name, air.Size, air.Transparency = "Air", Vector3.new(6, 4, 3), 1
	still(air)
	local glints = Instance.new("Part")
	glints.Name, glints.Size, glints.Transparency = "Glints", Vector3.new(4.9, 3.3, 0.1), 1
	still(glints)
	table.insert(pieces, { part = air, group = "Back", home = CFrame.identity, hinge = Vector3.zero, color = air.Color })
	table.insert(pieces, { part = glints, group = "Back", home = CFrame.new(0, 0, -1.15), hinge = Vector3.zero, color = air.Color })
	emitter(glints, SPARK, ColorSequence.new(CaseBox.colors()[3]), 0.42, 0.8, 4)
	local puff = emitter(air, SMOKE, ColorSequence.new(CaseBox.colors()[3]:Lerp(Color3.fromHex("c9a27a"), 0.6)), 1.5, 0.9, 0)
	puff.Speed, puff.SpreadAngle, puff.Drag, puff.LightEmission, puff.LightInfluence = NumberRange.new(3, 6), Vector2.new(180, 25), 4, 0, 0.6
	puff.Transparency = NumberSequence.new(0.65, 1)
	dust = puff

	screen.Parent, air.Parent, glints.Parent = copy, copy, copy
	if dress[name] then dress[name](air) end
	copy.Parent = parent
	return true
end

function CaseBox.puff()
	if dust then dust:Emit(16) end
end

-- Once a frame. `origin`: where the case stands, its front facing -Z.
function CaseBox.step(clock: number, origin: CFrame)
	local pose = CaseBox.pose
	local shake = pose.rattle
	local place = origin * CFrame.new(math.sin(clock * 61) * 0.05 * shake, pose.height + 0.06 * math.sin(clock * 1.7) * (1 - pose.dive), 0)
		* CFrame.Angles(0, 0, pose.tilt + math.sin(clock * 47) * 0.03 * shake)
	for _, extra in extras do extra(clock, place) end
	local fall = math.clamp((pose.open - 0.3) / 0.7, 0, 1) ^ 2
	local hinge = CFrame.new(0, -1.55, -0.02)
	local lid = place * hinge * CFrame.Angles(math.rad(-100) * fall, 0, 0) * hinge:Inverse()
	local flip = CFrame.Angles(math.rad(105) * math.min(1, pose.open * 4), 0, 0)
	for _, piece in pieces do
		local part = piece.part
		local pivot = CFrame.new(piece.hinge)
		local own = pivot * ((part:GetAttribute("Turn") or CFrame.identity) :: CFrame)
		if piece.group:sub(1, 5) == "Clasp" then own *= flip end
		local at = pivot:Inverse() * piece.home
		local tall = part:GetAttribute("Tall") :: number?
		if tall then -- flames grow upwards from their foot
			local full = part:GetAttribute("Full") :: Vector3
			part.Size = Vector3.new(full.X, full.Y * tall, full.Z)
			at = CFrame.new(at.X, at.Y * tall, at.Z)
		end
		part.CFrame = (if LID[piece.group] then lid else place) * own * at
	end
	if picture and glare and surface then
		surface.Brightness = 1 + 1.4 * pose.glare
		picture.ImageColor3 = Color3.new(pose.lit, pose.lit, pose.lit)
		glare.BackgroundTransparency = 1 - pose.glare
	end
	for _, e in emitters do
		e.Enabled = pose.dive < 0.1
		if pose.dive > 0.5 then e:Clear() end
	end
	local size = math.max(0.001, 1 - pose.dive * 2.5) -- out of the way of the wheel
	for _, part in loose do part.Size = ((part:GetAttribute("Full") or part.Size) :: Vector3) * size end
end

-- Where the camera is, from the case, and how many pixels wide the screen looks. `tall`: the wheel's height and the
-- view's in pixels; `tan`: of half the field of view.
function CaseBox.camera(clock: number, view: Vector2, wheelTall: number, tan: number, sway: boolean): (CFrame, number)
	local pose = CaseBox.pose
	local far = math.max(FIT.X / (view.X / view.Y), FIT.Y) / (2 * tan) * (1 + 0.18 * math.clamp(pose.open, 0, 1))
	local dock = SCREEN.Y / (DOCK * wheelTall / view.Y) / (2 * tan)
	local inside = math.min(SCREEN.Y, SCREEN.X * view.Y / view.X) * 0.85 / (2 * tan) -- nothing but the screen in view
	local v = pose.dive * pose.dive * (3 - 2 * pose.dive)
	local distance = far * (dock / far) ^ v
	distance += (math.min(inside, dock) - dock) * pose.through
	local rest = 1 - v
	local yaw = (0.26 + (if sway then 0.14 * math.sin(clock * 0.9) else 0)) * rest
	local target = Vector3.new(0, 0.35 - 0.55 * math.clamp(pose.open, 0, 1), 0):Lerp(Vector3.new(0, 0, SCREEN_Z), v)
	-- The case faces -Z, so the camera stands there and looks back.
	local cframe = CFrame.new(target) * CFrame.Angles(0, math.pi + yaw, 0) * CFrame.Angles(-0.13 * rest - 0.1 * pose.open * rest, 0, 0) * CFrame.new(0, 0, distance)
	return cframe, SCREEN.X / (2 * distance * tan) * view.Y
end

return CaseBox
