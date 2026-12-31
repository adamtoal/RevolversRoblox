--!strict
-- Crosshair where the player aims: four short lines around a gap, plus a centre dot (see
-- "Reference images/image.png"). It sits at the mouse cursor in third person, or the screen centre in
-- first person or on a controller (CameraController decides). Call CrosshairController.kick() when the
-- player fires: the crosshair is replaced by a ring of dots that fills in until the revolver is ready
-- again, then the crosshair returns. (The gap kick still runs but is hidden behind the ring while
-- FireCooldown is longer than CrosshairKickRecover.)
-- Below it, a horseshoe fills with gold while the shared movement cooldown runs, then flashes and fades (UI: adamtoal).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Camera = require(Config:WaitForChild("Camera") :: ModuleScript)
local Combat = require(Config:WaitForChild("Combat") :: ModuleScript)
local Movement = require(Config:WaitForChild("Movement") :: ModuleScript)
local Settings = require(Config:WaitForChild("Settings") :: ModuleScript) :: any
local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any
local inLobby = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("InLobby") :: ModuleScript) :: any
local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript)

local CrosshairController = {}

local RING_DOTS = 24
local RING_RADIUS = 22
local SHOE_BACK, SHOE_FILL, SHOE_GLOW = "rbxassetid://130011232124131", "rbxassetid://131038795836670", "rbxassetid://101353736122354"
local SHOE_SIZE, SHOE_OFFSET = 50, 48 -- pixels; from the crosshair centre down to the horseshoe's
local SHOE_START, SHOE_SWEEP = 22, 316 -- degrees anticlockwise from the top: where the metal starts, and how far it goes
local SHOE_IN, SHOE_FLASH, SHOE_OUT = 0.1, 0.16, 0.28 -- seconds to appear, to flash once ready, and to fade

local kickedAt = -math.huge

local function newBar(parent: Instance, size: UDim2): Frame
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Size = size
	bar.BackgroundColor3 = Color3.new(1, 1, 1)
	bar.BorderSizePixel = 0
	local outline = Instance.new("UIStroke")
	outline.Color = Color3.new(0, 0, 0)
	outline.Thickness = 1
	outline.Transparency = 0.3
	outline.Parent = bar
	bar.Parent = parent
	return bar
end

local function newImage(parent: Instance, image: string): ImageLabel
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Image = image
	label.Size = UDim2.fromScale(1, 1)
	label.Parent = parent
	return label
end

-- One half of the gold, which a turning gradient uncovers. Two halves, because one gradient can only cover half a turn.
local function newHalf(parent: Instance, side: number): UIGradient
	local clip = Instance.new("Frame")
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Position = UDim2.fromScale(side / 2, 0)
	clip.Size = UDim2.fromScale(0.5, 1)
	clip.Parent = parent
	local gold = newImage(clip, SHOE_FILL)
	gold.Position = UDim2.fromScale(-side, 0)
	gold.Size = UDim2.fromScale(2, 1)
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.52, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = gold
	return gradient
end

-- The player fired: widen the gap.
function CrosshairController.kick()
	kickedAt = os.clock()
end

-- Seconds since the player last fired. The kill sound waits for the gunshot's crack to pass.
function CrosshairController.sinceShot(): number
	return os.clock() - kickedAt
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

	PlayerSettings.follow("Crosshair", function(picked: number)
		local color = Color3.fromHex(Settings.CrosshairColors[picked])
		for _, parts in { crosshair, ring } do
			for _, part in parts do part.BackgroundColor3 = color end
		end
	end)

	-- A CanvasGroup, so the whole horseshoe fades as one.
	local shoe = Instance.new("CanvasGroup")
	shoe.Name = "Ability"
	shoe.AnchorPoint = Vector2.new(0.5, 0.5)
	shoe.Position = UDim2.fromOffset(0, SHOE_OFFSET)
	shoe.BackgroundTransparency = 1
	shoe.Parent = root
	newImage(shoe, SHOE_BACK)
	local leftGold, rightGold = newHalf(shoe, 0), newHalf(shoe, 1)
	local glow = newImage(shoe, SHOE_GLOW)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Downloads.later(Downloads.MATCH, { shoe }) -- or the gold is missing the first time

	-- After the camera step, so the crosshair matches this frame's aim.
	RunService:BindToRenderStep("RevolverCrosshair", Enum.RenderPriority.Camera.Value + 2, function()
		local p = CameraController.aimScreenPosition
		root.Position = UDim2.fromOffset(p.X, p.Y)
		root.Visible = CameraController.film == nil and not inLobby() -- the lobby has the normal mouse

		-- Kick: full extra gap right after a shot, easing back to normal over CrosshairKickRecover.
		local t = math.clamp((os.clock() - kickedAt) / Camera.CrosshairKickRecover, 0, 1)
		local extra = Camera.CrosshairKick * (1 - t) ^ 2
		local offset = Camera.CrosshairGap + extra + length / 2
		left.Position = UDim2.fromOffset(-offset, 0)
		right.Position = UDim2.fromOffset(offset, 0)
		up.Position = UDim2.fromOffset(0, -offset)
		down.Position = UDim2.fromOffset(0, offset)

		-- Both cooldowns: read from the simulation's attributes on our own (predicted) character. A kill ends them early.
		local character = Players.LocalPlayer.Character
		local characterRoot = character and character:FindFirstChild("HumanoidRootPart")
		local function timeLeft(name: string): number
			local readyAt = if characterRoot then characterRoot:GetAttribute(name) else nil
			return if typeof(readyAt) == "number" then readyAt - time() else -math.huge
		end

		-- While cooling down, the ring replaces the crosshair.
		local cooldown = 1 - timeLeft("FireReadyAt") / Combat.FireCooldown
		local coolingDown = cooldown < 1
		local lit = math.floor(math.clamp(cooldown, 0, 1) * RING_DOTS)
		for i, ringDot in ring do
			ringDot.Visible = coolingDown
			ringDot.BackgroundTransparency = if i <= lit then 0 else 0.75
		end
		for _, bar in crosshair do
			bar.Visible = not coolingDown
		end

		local remaining = timeLeft("AbilityReadyAt")
		shoe.Visible = remaining > -(SHOE_FLASH + SHOE_OUT)
		if not shoe.Visible then return end
		local filled = 1 - math.clamp(remaining / Movement.SharedAbilityCooldown, 0, 1)
		local angle = SHOE_START + SHOE_SWEEP * filled
		leftGold.Rotation = 180 - math.min(angle, 180)
		rightGold.Rotation = 180 - math.max(angle, 180)
		-- Ready: a small jump and a flash, then gone.
		local after = math.max(-remaining, 0)
		local size = SHOE_SIZE * (1 + 0.22 * math.sin(math.min(after / 0.2, 1) * math.pi))
		shoe.Size = UDim2.fromOffset(size, size)
		glow.ImageTransparency = if after > 0 then math.min(0.25 + after / 0.25, 1) else 1
		shoe.GroupTransparency = if after > 0
			then math.clamp((after - SHOE_FLASH) / SHOE_OUT, 0, 1)
			else 1 - math.clamp((Movement.SharedAbilityCooldown - remaining) / SHOE_IN, 0, 1)
	end)
end

return CrosshairController
