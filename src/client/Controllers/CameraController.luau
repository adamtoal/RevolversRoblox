--!strict
-- Camera, client-only visuals outside the simulation.
--   Third person: over the shoulder, free mouse cursor. Aim at whatever the cursor points at; hold right
--   mouse to turn the camera. On a controller, aim at the screen centre and turn with the right stick.
--   First person: mouse locked, aim at the screen centre, gun arm visible with damped sway.
-- Sends the aim direction (from the head toward the aim point) to the simulation through AimAction,
-- and through FaceAimAction whether the character should face it (first person only).
-- Scroll zooms the shoulder view between ZoomMin and ZoomMax; past ZoomMin it switches to first person.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Camera = require(Config:WaitForChild("Camera") :: ModuleScript)
local Combat = require(Config:WaitForChild("Combat") :: ModuleScript)

local player = Players.LocalPlayer
local userSettings = UserSettings():GetService("UserGameSettings")

-- Parts that stay visible in first person: the right arm holding the gun.
local FIRST_PERSON_VISIBLE = { RightUpperArm = true, RightLowerArm = true, RightHand = true }

local CameraController = {}

-- Where the crosshair goes, in screen pixels (read by CrosshairController).
CameraController.aimScreenPosition = Vector2.zero

local yaw = 0
local pitch = 0
local firstPerson = false
local zoom = Camera.ZoomDefault -- third-person camera distance
local turning = false -- right mouse held in third person
local gamepadLook = Vector2.zero
-- First-person sway: the arm's joints, parent first, and each part's standing pose relative to the camera.
local ARM_JOINTS = {
	{ part = "RightUpperArm", joint = "RightShoulder" },
	{ part = "RightLowerArm", joint = "RightElbow" },
	{ part = "RightHand", joint = "RightWrist" },
}
local armRest: { [string]: CFrame } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function usingGamepad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

local function onInputBegan(input: InputObject, processed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		turning = true
	end
	if processed then return end
	if input.KeyCode == Camera.ToggleKey or input.KeyCode == Camera.ToggleGamepadKey then
		firstPerson = not firstPerson
	end
end

local function onInputEnded(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		turning = false
	end
end

local function onInputChanged(input: InputObject, processed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		-- Scroll zooms the shoulder view; scrolling in past the closest distance switches to first person.
		if input.Position.Z > 0 then
			if not firstPerson then
				if zoom - Camera.ZoomStep < Camera.ZoomMin then
					firstPerson = true
				else
					zoom -= Camera.ZoomStep
				end
			end
		elseif firstPerson then
			firstPerson = false
			zoom = Camera.ZoomMin
		else
			zoom = math.min(zoom + Camera.ZoomStep, Camera.ZoomMax)
		end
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

-- First person: show only part of the arm's movement relative to the camera. `armRest` holds each arm
-- part's pose while standing still; while moving it stays put, and FirstPersonSway blends the moving pose
-- back in. Local and visual only: it changes this frame's arm joints, which the Animator overwrites again.
local function dampArm(character: Model, cameraCFrame: CFrame, deltaTime: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then return end
	local velocity = root.AssemblyLinearVelocity
	local standing = Vector2.new(velocity.X, velocity.Z).Magnitude < 1
	local ease = 1 - math.exp(-Camera.FirstPersonSwaySmoothing * deltaTime)

	-- Read every part's animated pose first: writing a parent joint moves the children.
	local targets = {}
	for _, link in ARM_JOINTS do
		local part = character:FindFirstChild(link.part) :: BasePart?
		local joint = part and part:FindFirstChild(link.joint) :: Motor6D?
		if part == nil or joint == nil or joint.Part0 == nil then return end
		local current = cameraCFrame:ToObjectSpace(part.CFrame)
		local rest = armRest[link.part] or current
		if standing then
			-- Standing: ease the rest pose toward the current one (it settles back after moving).
			rest = rest:Lerp(current, ease)
		end
		armRest[link.part] = rest
		table.insert(targets, { joint = joint, shown = cameraCFrame * rest:Lerp(current, Camera.FirstPersonSway) })
	end

	-- Parent first: part = Part0 * C0 * Transform * C1:Inverse(), solved for Transform.
	for _, target in targets do
		local joint = target.joint
		joint.Transform = joint.C0:Inverse() * (joint.Part0 :: BasePart).CFrame:Inverse() * target.shown * joint.C1
	end
end

local function scriptableBinding(actionName: string): InputBinding?
	local context = player:FindFirstChild("GameplayContext")
	local action = context and context:FindFirstChild(actionName)
	return action and action:FindFirstChild("Scriptable") :: InputBinding?
end

local function update(deltaTime: number)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if camera == nil or character == nil or head == nil then return end

	local gamepad = usingGamepad()
	local centreAim = firstPerson or gamepad

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Camera.FieldOfView
	if firstPerson then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	elseif turning then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	UserInputService.MouseIconEnabled = false -- the crosshair dot is the cursor

	-- Look input: mouse movement (first person, or right mouse held) plus right stick.
	local mouseDelta = Vector2.zero
	if firstPerson or turning then
		mouseDelta = UserInputService:GetMouseDelta() * Camera.MouseSensitivity * userSettings.MouseSensitivity
	end
	local stick = gamepadLook * Camera.GamepadSpeed * deltaTime
	yaw -= math.rad(mouseDelta.X + stick.X)
	pitch = math.clamp(pitch - math.rad(mouseDelta.Y - stick.Y), -math.rad(Camera.PitchLimit), math.rad(Camera.PitchLimit))

	local rotation = CFrame.fromOrientation(pitch, yaw, 0)
	local origin = head.Position
	rayParams.FilterDescendantsInstances = { character }
	local cameraCFrame
	if firstPerson then
		cameraCFrame = CFrame.new(origin) * rotation * CFrame.new(Camera.FirstPersonOffset)
	else
		-- Raycast from the head to the shoulder position so the camera never ends up behind a wall.
		local offset = Vector3.new(Camera.ShoulderOffset.X, Camera.ShoulderOffset.Y, zoom)
		local wanted = (CFrame.new(origin) * rotation * CFrame.new(offset)).Position
		local hit = Workspace:Raycast(origin, wanted - origin, rayParams)
		local position = if hit then hit.Position + (origin - wanted).Unit * Camera.WallPadding else wanted
		cameraCFrame = CFrame.new(position) * rotation
	end
	camera.CFrame = cameraCFrame
	camera.Focus = CFrame.new(origin)

	updateVisibility(character)
	if firstPerson then
		dampArm(character, cameraCFrame, deltaTime)
	else
		armRest = {}
	end

	-- Aim: screen centre, or the mouse cursor in third person.
	local screen = if centreAim then camera.ViewportSize / 2 else UserInputService:GetMouseLocation()
	CameraController.aimScreenPosition = screen
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * Combat.MaxRange, rayParams)
	local aimPoint = if hit then hit.Position else ray.Origin + ray.Direction * Combat.MaxRange
	local aimDirection = if firstPerson then cameraCFrame.LookVector else (aimPoint - origin).Unit

	local aimBinding = scriptableBinding("AimAction")
	if aimBinding and aimDirection == aimDirection then -- skip NaN (aim point exactly at the head)
		(aimBinding :: any):Fire(aimDirection)
	end
	-- First person: the character faces the camera. Third person: Roblox's normal turn-toward-walking.
	local faceBinding = scriptableBinding("FaceAimAction")
	if faceBinding then
		(faceBinding :: any):Fire(firstPerson)
	end
end

function CameraController.start()
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	UserInputService.InputChanged:Connect(onInputChanged)
	player.CharacterAdded:Connect(function()
		armRest = {}
	end)
	-- Run right after Roblox's own camera step, so ours wins.
	RunService:BindToRenderStep("RevolverCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraController

