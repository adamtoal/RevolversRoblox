--!strict
-- Dot crosshair where the player aims: the mouse cursor in third person, the screen centre in first
-- person or on a controller (CameraController decides). 1C adds the cooldown circle.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript)

local DOT_SIZE = 6

local CrosshairController = {}

function CrosshairController.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Crosshair"
	gui.IgnoreGuiInset = true -- full-screen coordinates, matching the mouse and camera
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10

	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromOffset(DOT_SIZE, DOT_SIZE)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.BorderSizePixel = 0

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dot

	local outline = Instance.new("UIStroke")
	outline.Color = Color3.new(0, 0, 0)
	outline.Thickness = 1
	outline.Parent = dot

	dot.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- After the camera step, so the dot matches this frame's aim.
	RunService:BindToRenderStep("RevolverCrosshair", Enum.RenderPriority.Camera.Value + 2, function()
		local p = CameraController.aimScreenPosition
		dot.Position = UDim2.fromOffset(p.X, p.Y)
	end)
end

return CrosshairController
