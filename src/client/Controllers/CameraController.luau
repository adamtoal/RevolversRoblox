--!strict
-- Camera, client-only visuals outside the simulation.
--   Third person: over the shoulder, free mouse cursor. Aim at whatever the cursor points at; hold right
--   mouse to turn the camera. On a controller, aim at the screen centre and turn with the right stick.
--   First person: mouse locked, aim at the screen centre. The real body is hidden and Viewmodel draws a
--   local copy of the gun arm with damped sway.
--   On a phone or tablet: aim at the screen centre in both views, a finger turns, two fingers zoom (TouchController), with aim assist.
-- Sends the aim direction (from the gun's muzzle toward the aim point; in first person from the eyes, so along the camera) to the simulation through
-- AimAction, the camera's look direction through LookAction, and through FaceCameraAction whether the
-- character should face it (first person only).
-- Hits on the camera ray that aren't in front of the muzzle are skipped, so a wall between your face
-- and the gun (gun poking past a corner) doesn't catch the shot.
-- Scroll zooms the shoulder view between ZoomMin and ZoomMax; past ZoomMin it switches to first person.
-- In the lobby it is always third person, so the mouse is free for the buttons; a match brings back the player's choice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Camera = require(Config:WaitForChild("Camera") :: ModuleScript)
local Combat = require(Config:WaitForChild("Combat") :: ModuleScript)
local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Revolver = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Revolver") :: ModuleScript)
local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any
local Touch = require(Config:WaitForChild("Touch") :: ModuleScript)
local AimAssist = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("AimAssist") :: ModuleScript) :: any
local Viewmodel = require(script.Parent:WaitForChild("Viewmodel") :: ModuleScript)
local inLobby = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("InLobby") :: ModuleScript) :: any
local bodyParts = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("BodyParts") :: ModuleScript) :: any
local newSmoother = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("StepSmoother") :: ModuleScript) :: any

local player = Players.LocalPlayer
local userSettings = UserSettings():GetService("UserGameSettings")

local CameraController = {}

-- Where the crosshair goes, in screen pixels (read by CrosshairController).
CameraController.aimScreenPosition = Vector2.zero
-- Studio-only test harness (HitDebugController): a world point to aim at instead of the crosshair.
CameraController.aimOverride = nil :: (() -> Vector3?)?

-- The flight before a match (MatchStartController): gets the normal view and gives the one to show instead, nil when it is over.
CameraController.film = nil :: ((CFrame) -> (CFrame?, number?))?

-- A finger is down to look around (TouchController).
CameraController.aiming = false

local yaw = 0
local pitch = 0
local firstPerson = false
local wantsFirst = false -- the player's choice, for matches
local facedFor: Model? = nil -- the character the view was turned for when it came into the match

local function inMatch(): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("Armed") ~= false
end

function CameraController.isFirstPerson(): boolean
	return firstPerson
end

local eyes: Vector3? = nil -- first person: where the aim was sent from this frame
local lastEyes: Vector3? = nil -- and the frame before: a shot is seen one frame after its aim was sent

-- Where your shot that was just seen (ShotCount went up) started: the eyes in first person, else the gun.
function CameraController.shotOrigin(character: Model): Vector3?
	local root, head = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("Head") :: BasePart?
	if root == nil or root:GetAttribute("ShotFromHead") ~= true then return Revolver.origin(character) end
	return lastEyes or (head and head.Position)
end

-- Looks level in this direction.
function CameraController.face(direction: Vector3)
	yaw, pitch = math.atan2(-direction.X, -direction.Z), 0
end

local zoom = Camera.ZoomDefault -- third-person camera distance
local pulledIn = 0 -- studs a wall behind you brings it closer
local turning = false -- right mouse held in third person
local gamepadLook = Vector2.zero
local fingerLook = Vector2.zero -- pixels since the last frame
local pinchedFrom = 0 -- the zoom when two fingers came down

-- The body itself moves every frame, but its animation (the head bobbing) only 60 times a second: that alone is smoothed.
local HEAD_JUMP = 3 -- studs
local smoothHead: (CFrame, number) -> CFrame = newSmoother(HEAD_JUMP)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local wallParams = RaycastParams.new() -- what pushes the camera in: walls, not somebody who walks past
wallParams.CollisionGroup = Participants.BODIES -- this group doesn't touch other bodies

local function usingGamepad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

local function onInputBegan(input: InputObject, processed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		turning = true
	end
	if processed or not inMatch() then return end
	if input.KeyCode == Camera.ToggleKey or input.KeyCode == Camera.ToggleGamepadKey then
		wantsFirst = not wantsFirst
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
				if zoom - Camera.ZoomStep >= Camera.ZoomMin then
					zoom -= Camera.ZoomStep
				elseif inMatch() then
					wantsFirst = true
				end
			end
		elseif firstPerson then
			wantsFirst = false
			zoom = Camera.ZoomMin
		else
			zoom = math.min(zoom + Camera.ZoomStep, Camera.ZoomMax)
		end
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		local v = Vector2.new(input.Position.X, input.Position.Y)
		gamepadLook = if v.Magnitude > Camera.GamepadDeadzone then v else Vector2.zero
	end
end

-- A finger moved this many pixels (TouchController).
function CameraController.turn(pixels: Vector2)
	fingerLook += pixels
end

function CameraController.pinchBegan()
	pinchedFrom = zoom
end

-- `spread`: how far apart the fingers are now, 1 = as when they came down. True: it went in or out of first person, start counting again.
function CameraController.pinch(spread: number): boolean
	if firstPerson then
		if spread > Touch.OutOfFirst then return false end
		wantsFirst, zoom = false, Camera.ZoomMin
		return true
	end
	local wanted = pinchedFrom / spread
	zoom = math.clamp(wanted, Camera.ZoomMin, Camera.ZoomMax)
	if wanted > Camera.ZoomMin * Touch.IntoFirst or not inMatch() then return false end
	wantsFirst = true
	return true
end

-- Hide the whole real body in first person (Viewmodel draws the gun arm instead); in shoulder view it fades when the camera gets close.
local function updateVisibility(character: Model, distance: number)
	local hidden = if firstPerson then 1 else math.clamp((Camera.FadeFrom - distance) / (Camera.FadeFrom - Camera.FadeTo), 0, 1)
	for _, part in bodyParts(character).parts do
		part.LocalTransparencyModifier = hidden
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
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if camera == nil or character == nil or head == nil or root == nil then return end

	-- A new life starts looking where the spawn looks, not where the last one ended.
	if facedFor ~= character then
		facedFor = character
		local facing = character:GetAttribute("SpawnFacing")
		if typeof(facing) == "Vector3" then CameraController.face(facing) end
	end

	firstPerson = wantsFirst and inMatch() and CameraController.film == nil
	local gamepad = usingGamepad()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local centreAim = firstPerson or gamepad or touch

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = PlayerSettings.get("FieldOfView")
	if touch then -- the "mouse" is a finger there, also the one that walks
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	elseif firstPerson then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	elseif turning then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	UserInputService.MouseIconEnabled = inLobby() and not gamepad and not touch and CameraController.film == nil -- in a match the crosshair is the cursor

	-- Look input: mouse movement (first person, or right mouse held) plus right stick.
	local mouseDelta = Vector2.zero
	if (firstPerson or turning) and not touch then
		mouseDelta = UserInputService:GetMouseDelta() * Camera.MouseSensitivity * userSettings.MouseSensitivity
	end
	local sensitivity = PlayerSettings.get("Sensitivity")
	local flip = if PlayerSettings.get("InvertY") then -1 else 1 -- up and down
	local stick = gamepadLook * Camera.GamepadSpeed * deltaTime * sensitivity
	mouseDelta *= sensitivity
	yaw -= math.rad(mouseDelta.X + stick.X)
	pitch = math.clamp(pitch - math.rad(mouseDelta.Y - stick.Y) * flip, -math.rad(Camera.PitchLimit), math.rad(Camera.PitchLimit))

	if touch then
		local turn = -fingerLook * Vector2.new(1, flip) * Touch.LookSpeed * sensitivity * math.rad(1)
		if inMatch() and CameraController.film == nil then turn = AimAssist.turn(camera.CFrame, turn, CameraController.aiming, deltaTime) else AimAssist.stop() end
		yaw += turn.X
		pitch = math.clamp(pitch + turn.Y, -math.rad(Camera.PitchLimit), math.rad(Camera.PitchLimit))
	end
	fingerLook = Vector2.zero

	local rotation = CFrame.fromOrientation(pitch, yaw, 0)
	local origin = root.CFrame * smoothHead(CFrame.new(root.CFrame:PointToObjectSpace(head.Position)), deltaTime).Position
	rayParams.FilterDescendantsInstances = { character }
	local cameraCFrame
	if firstPerson then
		cameraCFrame = CFrame.new(origin) * rotation * CFrame.new(Camera.FirstPersonOffset)
	else
		-- Raycast from the head to the shoulder position so the camera never ends up behind a wall.
		local offset = Vector3.new(Camera.ShoulderOffset.X * (if PlayerSettings.get("CameraSide") == 1 then -1 else 1), Camera.ShoulderOffset.Y, zoom)
		local wanted = (CFrame.new(origin) * rotation * CFrame.new(offset)).Position
		local hit = Workspace:Raycast(origin, wanted - origin, wallParams)
		local reach = (wanted - origin).Magnitude
		local target = if hit then math.min(reach - hit.Distance + Camera.WallPadding, reach) else 0
		pulledIn += (target - pulledIn) * (1 - math.exp(-deltaTime * (if target > pulledIn then Camera.WallIn else Camera.WallOut)))
		local position = wanted:Lerp(origin, math.min(pulledIn / reach, 1))
		cameraCFrame = CFrame.new(position) * rotation
	end
	local film = CameraController.film
	local shown, wider = nil, nil
	if film then shown, wider = film(cameraCFrame) end
	if shown == nil then CameraController.film = nil end
	camera.CFrame = shown or cameraCFrame
	camera.FieldOfView += wider or 0
	camera.Focus = CFrame.new(origin)

	-- Once dead, the death animation (DeathController) decides what's drawn: the real body stays hidden
	-- under its copy, and the gun arm goes away.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local alive = humanoid ~= nil and humanoid.Health > 0
	if alive then
		updateVisibility(character, (cameraCFrame.Position - origin).Magnitude)
	end
	if firstPerson and alive then
		Viewmodel.update(character, cameraCFrame, deltaTime)
	else
		Viewmodel.hide()
	end

	-- Aim: screen centre, or the mouse cursor in third person.
	local screen = if centreAim then camera.ViewportSize / 2 else UserInputService:GetMouseLocation()
	CameraController.aimScreenPosition = screen
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	lastEyes, eyes = eyes, if firstPerson then cameraCFrame.Position else nil
	local muzzle = eyes or Revolver.origin(character) or origin
	-- Find what the crosshair points at, skipping anything not in front of the gun (a wall between your
	-- face and the barrel, even at an angle): such hits are passed through and the ray continues.
	local start = ray.Origin
	local aimPoint = ray.Origin + ray.Direction * Combat.MaxRange
	for _ = 1, 5 do
		local hit = Workspace:Raycast(start, aimPoint - start, rayParams)
		if hit == nil then break end
		if (hit.Position - muzzle):Dot(ray.Direction) > 0.1 then
			aimPoint = hit.Position
			break
		end
		start = hit.Position + ray.Direction * 0.05
	end
	local bent = if touch and inMatch() then AimAssist.bend(ray) else nil
	if bent then aimPoint = bent end
	local override = CameraController.aimOverride and CameraController.aimOverride()
	if override then
		aimPoint = override
		local onScreen = camera:WorldToViewportPoint(override)
		CameraController.aimScreenPosition = Vector2.new(onScreen.X, onScreen.Y)
	end
	local toAim = aimPoint - muzzle
	local aimDirection = if toAim.Magnitude > 0.5 then toAim.Unit else ray.Direction

	local aimBinding = scriptableBinding("AimAction")
	if aimBinding then
		(aimBinding :: any):Fire(aimDirection)
	end
	-- Where the camera looks (dodges go left/right of it), and whether the character faces it
	-- (first person) or turns toward where it walks (third person).
	local lookBinding = scriptableBinding("LookAction")
	if lookBinding then
		(lookBinding :: any):Fire(cameraCFrame.LookVector)
	end
	local faceBinding = scriptableBinding("FaceCameraAction")
	if faceBinding then
		(faceBinding :: any):Fire(firstPerson)
	end
end

function CameraController.start()
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	UserInputService.InputChanged:Connect(onInputChanged)
	-- Run right after Roblox's own camera step, so ours wins.
	RunService:BindToRenderStep("RevolverCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraController

