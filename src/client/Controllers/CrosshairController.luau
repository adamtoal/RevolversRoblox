--!strict
-- Crosshair where the player aims: four short lines around a gap, plus a centre dot (see
-- "Reference images/image.png"). It sits at the mouse cursor in third person, or the screen centre in
-- first person or on a controller (CameraController decides). Call CrosshairController.kick() when the
-- player fires: the gap widens, then shrinks back. 1C calls it and adds the cooldown circle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Camera = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Camera") :: ModuleScript)
local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript)

local CrosshairController = {}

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

function CrosshairController.kick()
	kickedAt = os.clock()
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
	newBar(root, UDim2.fromOffset(thickness, thickness)) -- centre dot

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
	end)
end

return CrosshairController
