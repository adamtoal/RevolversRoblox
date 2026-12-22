--!strict
-- Over-the-shoulder camera with first person at any time. Client-only visuals, outside the simulation.
-- Also sends the camera's look direction to the simulation through AimAction every frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Camera = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Camera") :: ModuleScript)

local player = Players.LocalPlayer
local userSettings = UserSettings():GetService("UserGameSettings")

-- Parts that stay visible in first person: the right arm holding the gun.
local FIRST_PERSON_VISIBLE = { RightUpperArm = true, RightLowerArm = true, RightHand = true }

local CameraController = {}

local yaw = 0
local pitch = 0
local firstPerson = false
local gamepadLook = Vector2.zero

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function setFirstPerson(on: boolean)
	firstPerson = on
end

local function onInputBegan(input: InputObject, processed: boolean)
	if processed then return end
	if input.KeyCode == Camera.ToggleKey or input.KeyCode == Camera.ToggleGamepadKey then
		setFirstPerson(not firstPerson)
	end
end

local function onInputChanged(input: InputObject, processed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		setFirstPerson(input.Position.Z > 0)
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		local v = Vector2.new(input.Position.X, input.Position.Y)
		gamepadLook = if v.Magnitude > Camera.GamepadDeadzone then v else Vector2.zero
	end
end

-- Hide the body in first person except the gun arm; show everything in shoulder view.
local function updateVisibility(character: Model)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			local visible = not firstPerson
				or FIRST_PERSON_VISIBLE[part.Name] == true and part.Parent == character
				or part:FindFirstAncestor("Revolver") ~= nil
			part.LocalTransparencyModifier = if visible then 0 else 1
		end
	end
end

local function aimBinding(): InputBinding?
	local context = player:FindFirstChild("GameplayContext")
	local action = context and context:FindFirstChild("AimAction")
	return action and action:FindFirstChild("Scriptable") :: InputBinding?
end

local function update(deltaTime: number)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if camera == nil or character == nil or head == nil then return end

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Camera.FieldOfView
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = false

	-- Look input: mouse movement plus right stick.
	local mouseDelta = UserInputService:GetMouseDelta() * Camera.MouseSensitivity * userSettings.MouseSensitivity
	local stick = gamepadLook * Camera.GamepadSpeed * deltaTime
	yaw -= math.rad(mouseDelta.X + stick.X)
	pitch = math.clamp(pitch - math.rad(mouseDelta.Y - stick.Y), -math.rad(Camera.PitchLimit), math.rad(Camera.PitchLimit))

	local rotation = CFrame.fromOrientation(pitch, yaw, 0)
	local origin = head.Position
	local cameraCFrame
	if firstPerson then
		cameraCFrame = CFrame.new(origin) * rotation * CFrame.new(Camera.FirstPersonOffset)
	else
		-- Raycast from the head to the shoulder position so the camera never ends up behind a wall.
		local wanted = (CFrame.new(origin) * rotation * CFrame.new(Camera.ShoulderOffset)).Position
		rayParams.FilterDescendantsInstances = { character }
		local hit = Workspace:Raycast(origin, wanted - origin, rayParams)
		local position = if hit then hit.Position + (origin - wanted).Unit * Camera.WallPadding else wanted
		cameraCFrame = CFrame.new(position) * rotation
	end
	camera.CFrame = cameraCFrame
	camera.Focus = CFrame.new(origin)

	updateVisibility(character)

	local binding = aimBinding()
	if binding then
		(binding :: any):Fire(cameraCFrame.LookVector)
	end
end

function CameraController.start()
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputChanged:Connect(onInputChanged)
	-- Run right after Roblox's own camera step, so ours wins.
	RunService:BindToRenderStep("RevolverCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraController
