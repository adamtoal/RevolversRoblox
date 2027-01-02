--!strict
-- Spawn protection's look, on everyone (numbers: Config/Ghost). The server puts an invisible ForceField in a protected character, with the
-- attribute Until: when it runs out on the server's clock. A shot takes it away sooner (ShotService).
-- In first person your hand and gun are the ghost, because the body is hidden there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Ghost") :: ModuleScript)
local AuraLooks = require(Shared:WaitForChild("Config"):WaitForChild("Auras") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local SmoothMotionController = require(script.Parent:WaitForChild("SmoothMotionController") :: ModuleScript)
local Viewmodel = require(script.Parent:WaitForChild("Viewmodel") :: ModuleScript)

type Ghost = {
	things: { any }, -- parts and decals
	watch: RBXScriptConnection,
	edge: Highlight,
	made: { Instance },
	mist: { ParticleEmitter },
	light: Beam?, foot: BasePart?,
	grown: number, solid: number, -- both 0 to 1
}

local LIMBS = { "LeftLowerLeg", "RightLowerLeg", "LeftUpperLeg", "RightUpperLeg", "LowerTorso", "UpperTorso", "LeftLowerArm", "RightLowerArm", "LeftUpperArm", "RightUpperArm", "Head" }

local GhostController = {}

local ghosts: { [Model]: Ghost } = {} -- by the body, or the first-person hand

-- TeamOutlineController leaves these bodies alone: Roblox draws one Highlight per body.
function GhostController.has(character: Model): boolean
	return ghosts[character] ~= nil
end

local function emitter(parent: BasePart): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Color, e.LightInfluence, e.LightEmission = "Ghost", AuraLooks.Glow, ColorSequence.new(Config.Color), 0, 0.3
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.Speed = NumberRange.new(0)
	e.Parent = parent
	return e
end

local function fades(show: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 1 - show), NumberSequenceKeypoint.new(0.6, 1 - show), NumberSequenceKeypoint.new(1, 1) })
end

local function become(body: Model, hand: boolean): Ghost
	local things: { any } = {}
	local function add(d: Instance)
		if d:IsA("BasePart") or d:IsA("Decal") then table.insert(things, d) end
	end
	for _, d in body:GetDescendants() do add(d) end

	local edge = Instance.new("Highlight")
	edge.Name, edge.DepthMode, edge.FillColor, edge.OutlineColor = "Ghost", Enum.HighlightDepthMode.Occluded, Config.Color, Config.Edge
	edge.FillTransparency, edge.OutlineTransparency, edge.Adornee, edge.Parent = 1, 1, body, Workspace
	local ghost: Ghost = { things = things, watch = body.DescendantAdded:Connect(add), edge = edge, made = { edge }, mist = {}, light = nil, foot = nil, grown = 0, solid = 0 }
	if hand then return ghost end

	for _, name in LIMBS do
		local limb = body:FindFirstChild(name)
		if not (limb and limb:IsA("BasePart")) then continue end
		local haze = emitter(limb)
		haze.LockedToPart, haze.Rate, haze.Lifetime, haze.ZOffset = true, 7, NumberRange.new(0.5, 0.8), -0.7 -- behind the body
		haze.Size, haze.Transparency = NumberSequence.new(math.max(limb.Size.X, limb.Size.Z) + Config.HazeReach), fades(Config.HazeShow)
		table.insert(ghost.mist, haze)
		table.insert(ghost.made, haze)
	end

	local foot = Instance.new("Part") -- at the boots: the mist, and the light that runs up from there
	foot.Name, foot.Anchored, foot.CanCollide, foot.CanQuery, foot.CanTouch, foot.Transparency, foot.Size = "Ghost", true, false, false, false, 1, Vector3.new(3, 0.2, 3)
	local mist = emitter(foot)
	mist.Rate, mist.Lifetime, mist.RotSpeed = Config.MistRate, NumberRange.new(0.5, 0.9), NumberRange.new(-40, 40)
	mist.Speed, mist.SpreadAngle, mist.Drag = NumberRange.new(0.4, 1.4), Vector2.new(80, 80), 1.5
	mist.Size, mist.Squash, mist.Transparency = NumberSequence.new(0.7, 1.5), NumberSequence.new(-0.5), fades(Config.MistShow)
	table.insert(ghost.mist, mist)
	local left, right, light = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	left.Name, right.Name, left.Parent, right.Parent = "Left", "Right", foot, foot
	light.Attachment0, light.Attachment1, light.FaceCamera, light.Segments, light.LightEmission, light.LightInfluence = left, right, true, 1, 1, 0
	light.Texture, light.TextureMode, light.TextureLength, light.TextureSpeed = AuraLooks.Glow, Enum.TextureMode.Stretch, 1, 0
	light.Color, light.Width0, light.Width1, light.Brightness, light.ZOffset = ColorSequence.new(Config.Edge), Config.Light, Config.Light, 2, 1.5
	light.Transparency, light.Parent = NumberSequence.new(1), foot
	foot.Parent = Workspace
	table.insert(ghost.made, foot)
	ghost.foot, ghost.light = foot, light
	return ghost
end

local function leave(body: Model)
	local ghost = ghosts[body]
	ghosts[body] = nil
	ghost.watch:Disconnect()
	for _, thing in ghost.made do thing:Destroy() end
	local hidden = body == Players.LocalPlayer.Character and Viewmodel.shown() ~= nil -- first person: CameraController hides the body
	if not hidden then
		for _, thing in ghost.things do thing.LocalTransparencyModifier = 0 end
	end
end

local function draw(body: Model, ghost: Ghost, camera: Camera)
	local shown = ghost.grown * (1 - ghost.solid ^ 3)
	ghost.edge.FillTransparency, ghost.edge.OutlineTransparency = 1 - Config.Tint * shown, 1 - Config.EdgeShow * shown
	local foot, light = ghost.foot, ghost.light
	if foot == nil or light == nil then -- the first-person hand
		for _, thing in ghost.things do thing.LocalTransparencyModifier = Config.HandClear * shown end
		return
	end

	local root, humanoid = body:FindFirstChild("HumanoidRootPart") :: BasePart?, body:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil then return end
	local own = body == Players.LocalPlayer.Character
	local hidden = own and Viewmodel.shown() ~= nil
	local at = SmoothMotionController.drawn(root).Position
	local feet = at.Y - root.Size.Y / 2 - humanoid.HipHeight
	local tall = at.Y + 3 - feet
	local line = -Config.Soft + ghost.solid * (1 + 2 * Config.Soft) -- everything below it is solid
	ghost.edge.Enabled = not hidden
	if not hidden then
		for _, thing in ghost.things do
			local part = if thing:IsA("BasePart") then thing else thing.Parent
			if not part:IsA("BasePart") then continue end
			local height = math.clamp((part.Position.Y - feet) / tall, 0, 1)
			local clear = Config.Clear + (Config.ClearFeet - Config.Clear) * math.clamp(1 - height / 0.35, 0, 1)
			local still = math.clamp((height - line) / Config.Soft + 0.5, 0, 1)
			local mine = clear * ghost.grown * still
			-- Your own body also fades when the camera is close to it (CameraController set that this frame).
			thing.LocalTransparencyModifier = if own and thing:IsA("BasePart") then math.max(mine, thing.LocalTransparencyModifier) else mine
		end
	end

	local seen = not hidden and (at - camera.CFrame.Position).Magnitude < Config.Far
	for _, e in ghost.mist do e.Enabled = seen and ghost.solid == 0 end
	local across = camera.CFrame.RightVector
	foot.CFrame = CFrame.new(at.X, feet + 0.15, at.Z)
	local up = math.max(line, 0) * tall
	for _, side in { -1, 1 } do
		(foot:FindFirstChild(if side < 0 then "Left" else "Right") :: Attachment).WorldPosition = foot.Position + Vector3.yAxis * up + across * side * 2.6
	end
	local bright = if hidden then 0 else math.sin(ghost.solid * math.pi) ^ 0.5
	light.Transparency = NumberSequence.new(1 - bright)
end

function GhostController.start()
	RunService:BindToRenderStep("Ghosts", Enum.RenderPriority.Last.Value, function(dt)
		local camera = Workspace.CurrentCamera
		if camera == nil then return end
		local clock = Workspace:GetServerTimeNow()
		local left: { [Model]: number } = {} -- seconds of protection each body still has; not in here: no protection
		for _, who in Participants.all() do
			local character = Participants.character(who)
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local shield = character and character:FindFirstChildOfClass("ForceField")
			local ends = shield and shield:GetAttribute("Until")
			if character == nil or humanoid == nil or humanoid.Health <= 0 or type(ends) ~= "number" then continue end
			left[character] = ends - clock
			local hand = if who == Players.LocalPlayer then Viewmodel.shown() else nil
			if hand then left[hand] = ends - clock end
		end
		for body, seconds in left do
			if ghosts[body] or seconds <= 0 or body.Name ~= "Viewmodel" and body:FindFirstChild("Head") == nil then continue end
			ghosts[body] = become(body, body.Name == "Viewmodel")
		end
		for body, ghost in ghosts do
			local seconds = left[body]
			ghost.grown = math.min(ghost.grown + dt / Config.FadeIn, 1)
			ghost.solid = if seconds then math.max(ghost.solid, 1 - seconds / Config.Solid) else ghost.solid + dt / Config.Snap
			local humanoid = body:FindFirstChildOfClass("Humanoid")
			local gone = body.Parent == nil or ghost.foot ~= nil and (humanoid == nil or humanoid.Health <= 0)
			if gone or ghost.solid >= 1 then leave(body) else draw(body, ghost, camera) end
		end
	end)
end

return GhostController
