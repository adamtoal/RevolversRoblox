--!strict
-- Crosshair where the player aims: four short lines around a gap, plus a centre dot (see
-- "Reference images/image.png"). It sits at the mouse cursor in third person, or the screen centre in
-- first person or on a controller (CameraController decides). Call CrosshairController.kick() when the
-- player fires: the crosshair is replaced by a ring of dots that fills in until the revolver is ready
-- again, then the crosshair returns. (The gap kick still runs but is hidden behind the ring while
-- FireCooldown is longer than CrosshairKickRecover.) CrosshairController.hitMarker() flashes a red X when the server confirms a kill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Camera = require(Config:WaitForChild("Camera") :: ModuleScript)
local Combat = require(Config:WaitForChild("Combat") :: ModuleScript)
local Movement = require(Config:WaitForChild("Movement") :: ModuleScript)
local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript)

local CrosshairController = {}

local RING_DOTS = 24
local RING_RADIUS = 22
local HIT_MARKER_TIME = 0.3
local ABILITY_BAR_WIDTH = 36
local ABILITY_BAR_OFFSET = 34 -- pixels below the crosshair centre

local kickedAt = -math.huge
local hitAt = -math.huge

local function newBar(parent: Instance, size: UDim2, color: Color3?): Frame
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Size = size
	bar.BackgroundColor3 = color or Color3.new(1, 1, 1)
	bar.BorderSizePixel = 0
	local outline = Instance.new("UIStroke")
	outline.Color = Color3.new(0, 0, 0)
	outline.Thickness = 1
	outline.Transparency = 0.3
	outline.Parent = bar
	bar.Parent = parent
	return bar
end

-- The player fired: widen the gap and start the cooldown ring.
function CrosshairController.kick()
	kickedAt = os.clock()
end

-- The server confirmed this player's shot eliminated someone.
function CrosshairController.hitMarker()
	hitAt = os.clock()
end

function CrosshairController.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Crosshair"
	gui.IgnoreGuiInset = true -- full-screen coordinates, matching the mouse and camera
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10

	local root = Instance.new("Frame")
	root.Name = "Crosshair"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Size = UDim2.fromOffset(0, 0)
	root.BackgroundTransparency = 1
	root.Parent = gui

	local length, thickness = Camera.CrosshairLineLength, Camera.CrosshairThickness
	local horizontal = UDim2.fromOffset(length, thickness)
	local vertical = UDim2.fromOffset(thickness, length)
	local left = newBar(root, horizontal)
	local right = newBar(root, horizontal)
	local up = newBar(root, vertical)
	local down = newBar(root, vertical)
	local dot = newBar(root, UDim2.fromOffset(thickness, thickness)) -- centre dot
	local crosshair = { left, right, up, down, dot }

	-- Cooldown ring: dots clockwise from the top, lit as the cooldown runs out.
	local ring: { Frame } = {}
	for i = 1, RING_DOTS do
		local angle = (i - 1) / RING_DOTS * math.pi * 2
		local dot = newBar(root, UDim2.fromOffset(3, 3))
		dot.Position = UDim2.fromOffset(math.sin(angle) * RING_RADIUS, -math.cos(angle) * RING_RADIUS)
		ring[i] = dot
	end

	-- Hit marker: a red X of four short diagonal bars.
	local hitMarker: { Frame } = {}
	for i = 0, 3 do
		local degrees = 45 + 90 * i
		local bar = newBar(root, UDim2.fromOffset(8, 2), Color3.fromRGB(255, 60, 60))
		bar.Position = UDim2.fromOffset(math.cos(math.rad(degrees)) * 10, math.sin(math.rad(degrees)) * 10)
		bar.Rotation = degrees
		table.insert(hitMarker, bar)
	end

	-- Ability cooldown bar under the crosshair (double jump, roll, dodges share one cooldown).
	-- Placeholder look until the UI owner designs it.
	local abilityBack = newBar(root, UDim2.fromOffset(ABILITY_BAR_WIDTH, 3))
	abilityBack.Position = UDim2.fromOffset(0, ABILITY_BAR_OFFSET)
	abilityBack.BackgroundTransparency = 0.75
	local abilityFill = newBar(abilityBack, UDim2.fromOffset(0, 3))
	abilityFill.AnchorPoint = Vector2.new(0, 0)
	abilityFill.Position = UDim2.fromOffset(0, 0)
	local fillStroke = abilityFill:FindFirstChildOfClass("UIStroke")
	if fillStroke then
		fillStroke.Enabled = false
	end

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- After the camera step, so the crosshair matches this frame's aim.
	RunService:BindToRenderStep("RevolverCrosshair", Enum.RenderPriority.Camera.Value + 2, function()
		local p = CameraController.aimScreenPosition
		root.Position = UDim2.fromOffset(p.X, p.Y)

		-- Kick: full extra gap right after a shot, easing back to normal over CrosshairKickRecover.
		local t = math.clamp((os.clock() - kickedAt) / Camera.CrosshairKickRecover, 0, 1)
		local extra = Camera.CrosshairKick * (1 - t) ^ 2
		local offset = Camera.CrosshairGap + extra + length / 2
		left.Position = UDim2.fromOffset(-offset, 0)
		right.Position = UDim2.fromOffset(offset, 0)
		up.Position = UDim2.fromOffset(0, -offset)
		down.Position = UDim2.fromOffset(0, offset)

		-- While cooling down, the ring replaces the crosshair. Timed locally from when the shot showed.
		local cooldown = (os.clock() - kickedAt) / Combat.FireCooldown
		local coolingDown = cooldown < 1
		local lit = math.floor(math.clamp(cooldown, 0, 1) * RING_DOTS)
		for i, ringDot in ring do
			ringDot.Visible = coolingDown
			ringDot.BackgroundTransparency = if i <= lit then 0 else 0.75
		end
		for _, bar in crosshair do
			bar.Visible = not coolingDown
		end

		local showHit = os.clock() - hitAt < HIT_MARKER_TIME
		for _, bar in hitMarker do
			bar.Visible = showHit
		end

		-- Ability cooldown: read from the simulation's attribute on our own (predicted) character.
		local character = Players.LocalPlayer.Character
		local characterRoot = character and character:FindFirstChild("HumanoidRootPart")
		local readyAt = if characterRoot then characterRoot:GetAttribute("AbilityReadyAt") else nil
		local remaining = if typeof(readyAt) == "number" then readyAt - time() else 0
		abilityBack.Visible = remaining > 0
		local filled = 1 - math.clamp(remaining / Movement.SharedAbilityCooldown, 0, 1)
		abilityFill.Size = UDim2.fromOffset(math.floor(ABILITY_BAR_WIDTH * filled), 3)
	end)
end

return CrosshairController
