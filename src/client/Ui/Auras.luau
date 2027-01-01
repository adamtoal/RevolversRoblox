--!strict
-- Draws a killstreak aura on a character (looks and numbers: Shared/Config/Auras): an outline that follows the real body, haze behind the limbs, faint wisps of fire, embers.
--   local aura = Auras.new(character, level) (or Auras.new(viewmodel, level, true) for the first-person hand and gun) ; aura:pop() when the level is reached ; aura:update(dt, camera) every frame, false once it is gone ; aura:stop() fades it out

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Auras") :: ModuleScript)
local Graphics = require(script.Parent:WaitForChild("Graphics") :: ModuleScript) :: any

-- Each part, and how far along the gradient it is.
local LIMBS = {
	LeftFoot = 0, RightFoot = 0, LeftLowerLeg = 0.15, RightLowerLeg = 0.15, LeftUpperLeg = 0.35, RightUpperLeg = 0.35, LowerTorso = 0.5, LeftHand = 0.45, RightHand = 0.45,
	LeftLowerArm = 0.55, RightLowerArm = 0.55, LeftUpperArm = 0.7, RightUpperArm = 0.7, UpperTorso = 0.75, Head = 1,
}
local LIMB_COUNT = 15

local HAND = { RightLowerArm = 0, RightHand = 0.35, Body = 0.65, Barrel = 1 } -- the last two are the gun

local Auras = {}
Auras.__index = Auras
Auras.covered = {} :: { [Model]: boolean } -- bodies that show another outline right now (TeamOutlineController)

local function emitter(part: BasePart, from: Color3, to: Color3): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Aura"
	e.Texture, e.Color, e.LightInfluence = Config.Glow, ColorSequence.new(from, to), 0
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = part
	return e
end

function Auras.new(character: Model, level: number, hand: boolean?): any
	local names = if hand then HAND else LIMBS
	local size = if hand then Config.HandSize else 1 -- right in front of the camera everything is smaller
	local look = Config.Levels[level]
	local fire = Graphics.level().AuraFire
	local edge = Instance.new("Highlight")
	edge.Name = "Aura"
	edge.Adornee, edge.DepthMode, edge.FillColor = character, Enum.HighlightDepthMode.Occluded, look.From
	edge.FillTransparency, edge.OutlineTransparency = 1, 1

	local made: { Instance }, haze: { ParticleEmitter }, embers: { ParticleEmitter } = { edge }, {}, {}
	for name, along in names do
		local part = character:FindFirstChild(name)
		if not (part and part:IsA("BasePart")) then continue end
		local color = look.From:Lerp(look.To, along)
		if fire then
			local h = emitter(part, color, color)
			h.LockedToPart, h.Rate, h.Lifetime, h.Speed = true, 7, NumberRange.new(0.9, 1.3), NumberRange.new(0)
			h.ZOffset, h.LightEmission = -0.7 * size, 0.35 -- behind the body, so it only shows round the edge
			h.Size = NumberSequence.new(if hand then Config.HandHaze else math.max(part.Size.X, part.Size.Z) + Config.HazeReach)
			h.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1 - look.HazeShow), NumberSequenceKeypoint.new(0.6, 1 - look.HazeShow), NumberSequenceKeypoint.new(1, 1) })
			table.insert(haze, h)
			table.insert(made, h)

			-- Soft wisps of fire. They rise by acceleration, which is always straight up, whichever way the limb points.
			local f = emitter(part, color, look.To)
			f.Rate, f.Lifetime, f.Speed, f.Acceleration = Config.FlameRate, if hand then NumberRange.new(0.4, 0.65) else NumberRange.new(0.6, 1), NumberRange.new(0), Vector3.new(0, Config.FlameRise * size, 0)
			f.LockedToPart = hand == true -- or it would stay behind when you turn or run
			f.ZOffset, f.LightEmission = -0.5 * size, 0.4
			f.Size, f.Squash = NumberSequence.new(0.7 * size, 0.05 * size), NumberSequence.new(1.1, 2.3) -- thinner and longer as they rise
			f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 1 - look.FlameShow), NumberSequenceKeypoint.new(0.6, 1 - look.FlameShow), NumberSequenceKeypoint.new(1, 1) })
			table.insert(embers, f)
			table.insert(made, f)
		end

		local s = emitter(part, color, look.To)
		s.Rate, s.Lifetime, s.Speed, s.EmissionDirection = look.Embers / LIMB_COUNT, NumberRange.new(0.7, 1.2), NumberRange.new(0.3 * size, 0.8 * size), Enum.NormalId.Top
		s.LockedToPart = hand == true
		s.SpreadAngle, s.Acceleration, s.Drag, s.LightEmission = Vector2.new(180, 180), Vector3.new(0, 3.2 * size, 0), 1, 0.7
		s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.22 * size), NumberSequenceKeypoint.new(1, 0) })
		s.Transparency = NumberSequence.new(0)
		table.insert(embers, s)
		table.insert(made, s)
	end

	edge.Parent = Workspace
	return setmetatable({ character = character, root = if hand then "RightHand" else "HumanoidRootPart", look = look, edge = edge, made = made, haze = haze, embers = embers, time = 0, grown = 0, popped = math.huge, stopping = false }, Auras)
end

-- The moment the level is reached: the body lights up for a blink and throws off embers.
function Auras.pop(self: any)
	self.popped = 0
	for _, e in self.embers do e:Emit(Config.PopEmbers) end
end

function Auras.stop(self: any)
	self.stopping = true
	for _, list in { self.haze, self.embers } do
		for _, e in list do e.Enabled = false end
	end
end

function Auras.destroy(self: any)
	for _, thing in self.made do thing:Destroy() end
end

function Auras.update(self: any, dt: number, camera: Camera): boolean
	local root = self.character:FindFirstChild(self.root)
	if self.edge.Parent == nil or root == nil or self.character.Parent == nil then
		self:destroy()
		return false
	end
	self.time += dt
	self.popped += dt
	self.grown = math.clamp(self.grown + (if self.stopping then -dt / Config.FadeOut else dt / Config.FadeIn), 0, 1)
	if self.stopping and self.grown <= 0 then
		self:destroy()
		return false
	end

	local look = self.look
	local head = self.character:FindFirstChild("Head")
	local seen = (root.Position - camera.CFrame.Position).Magnitude < Config.Far and not (head and head.LocalTransparencyModifier > 0.9) -- own body in first person
	if seen ~= self.seen then
		self.seen = seen
		for _, list in { self.haze, self.embers } do
			for _, e in list do
				e.Enabled = seen and not self.stopping
				if not seen then e:Clear() end
			end
		end
	end

	-- Roblox draws one Highlight per body, and even a disabled one can block the other: so it also lets go of the body.
	local shown = seen and not Auras.covered[self.character]
	self.edge.Enabled, self.edge.Adornee = shown, if shown then self.character else nil

	local breath = 0.5 - 0.5 * math.cos(self.time / Config.Breath * math.pi * 2)
	local flash = math.max(0, 1 - self.popped / Config.PopTime) ^ 2
	local show = Config.EdgeShow
	self.edge.OutlineColor = look.From:Lerp(look.To, math.max(breath, flash))
	self.edge.OutlineTransparency = 1 - self.grown * math.max(show.Min + (show.Max - show.Min) * breath, flash)
	self.edge.FillTransparency = 1 - self.grown * flash * Config.PopFill
	return true
end

return Auras
