--!strict
-- Playing with fingers, on a phone or tablet (numbers: Config/Touch). Drives the hand-built StarterGui.TouchControls: Shoot and Roll.
--   Walking and jumping: Roblox's own thumbstick and jump button. `Pad` lies exactly over that button, so ours sit around it on every screen.
--   Looking: drag anywhere else. Two fingers there zoom, all the way into first person and out again.
--   Shoot: hold it and drag to look around, let go to fire. It never fires by itself.
--   Roll: as soon as a finger lands on it or just beside it (Touch.RollReach). Not through the button's own events or InputBinding.UIButton:
--   those missed taps that landed on the edge, and the binding could stay pressed, after which no tap counted.
-- Turning, zooming and aim assist happen in CameraController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Touch = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Touch") :: ModuleScript)
local Round = require(ReplicatedStorage.Shared:WaitForChild("Round") :: ModuleScript)
local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript) :: any
local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript) :: any
local inLobby = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("InLobby") :: ModuleScript) :: any

local STICK = Vector2.new(0.4, 1 / 3) -- Roblox's thumbstick: left of this part of the screen, below that one (measured under the top bar)
local DIMMED = 0.55 -- of a button that isn't ready yet

local TouchController = {}

local me = Players.LocalPlayer
local gui: any
local buttons: { [string]: any } = {}
local fingers: { [InputObject]: Vector2 } = {} -- that look around, and where they were
local stick: InputObject? = nil
local shooting: InputObject? = nil -- the finger on Shoot
local rolling: InputObject? = nil -- the finger on Roll
local spread = 0 -- pixels between two fingers when the pinch began; 0 = no pinch
type Press = { asked: number, releaseAt: number } -- asked: when the player wanted it; releaseAt: when the press ends, 0 = not pressed
local shot: Press = { asked = -math.huge, releaseAt = 0 }
local roll: Press = { asked = -math.huge, releaseAt = 0 }

local function onTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function at(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

local function free(): { InputObject }
	local list = {}
	for input in fingers do
		if input ~= shooting then table.insert(list, input) end
	end
	return list
end

local function apart(list: { InputObject }): number
	return math.max((at(list[1]) - at(list[2])).Magnitude, 1)
end

local function press(button: any, down: boolean)
	TweenService:Create(button.Scale, TweenInfo.new(Touch.PressedTime), { Scale = if down then Touch.PressedScale else 1 }):Play()
end

local function countFingers()
	local list = free()
	spread = if #list == 2 then apart(list) else 0
	if spread > 0 then CameraController.pinchBegan() end
end

local function letGo()
	if shooting == nil then return end
	fingers[shooting :: InputObject], shooting = nil, nil
	press(buttons.Shoot, false)
end

local function began(input: InputObject, processed: boolean)
	if input.UserInputType ~= Enum.UserInputType.Touch or not onTouch() then return end
	local screen = (Workspace.CurrentCamera :: Camera).ViewportSize
	local position = at(input)
	if stick and stick.UserInputState == Enum.UserInputState.End then stick = nil end
	if stick == nil and position.X < screen.X * STICK.X and position.Y > (screen.Y + gui.AbsolutePosition.Y) * STICK.Y then
		stick = input
		return
	end
	local button = buttons.Roll
	if button.Visible and (position - button.AbsolutePosition - button.AbsoluteSize / 2).Magnitude < button.AbsoluteSize.X / 2 * Touch.RollReach then
		rolling, roll.asked = input, os.clock()
		press(button, true)
		return
	end
	if processed or input == shooting then return end
	fingers[input] = position
	countFingers()
end

local function changed(input: InputObject)
	local before = fingers[input]
	if before == nil then return end
	local now = at(input)
	fingers[input] = now
	if spread > 0 and input ~= shooting then
		if CameraController.pinch(apart(free()) / spread) then countFingers() end
	else
		CameraController.turn(now - before)
	end
end

local function ended(input: InputObject)
	if input == stick then stick = nil end
	if input == rolling then
		rolling = nil
		press(buttons.Roll, false)
	end
	if input == shooting then
		if input.UserInputState ~= Enum.UserInputState.Cancel then shot.asked = os.clock() end
		letGo()
	elseif fingers[input] then
		fingers[input] = nil
		countFingers()
	end
end

-- Presses the action once, as soon as it can, if it was asked for less than `early` seconds ago.
local function drive(name: string, press: Press, early: number, can: boolean)
	local context = me:FindFirstChild("GameplayContext")
	local action = context and context:FindFirstChild(name)
	local binding = action and action:FindFirstChild("Scriptable") :: any
	if binding == nil then return end
	if press.releaseAt > 0 and os.clock() >= press.releaseAt then
		press.releaseAt = 0
		binding:Fire(false)
	elseif press.releaseAt == 0 and can and os.clock() - press.asked < early then
		press.asked, press.releaseAt = -math.huge, os.clock() + Touch.Press
		binding:Fire(true)
	end
end

local function ready(attribute: string): boolean
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and ((root:GetAttribute(attribute) or 0) :: number) <= time() and not Round.frozen()
end

-- Roblox's jump button: other size and place on a small screen than on a big one, and made anew at times.
local function placePad(): boolean
	local touchGui = me.PlayerGui:FindFirstChild("TouchGui")
	local jump = touchGui and touchGui:FindFirstChild("JumpButton", true) :: GuiObject?
	if jump == nil or not jump.Visible then return false end
	local position, size = jump.AbsolutePosition - gui.AbsolutePosition, jump.AbsoluteSize
	gui.Pad.Position, gui.Pad.Size = UDim2.fromOffset(position.X, position.Y), UDim2.fromOffset(size.X, size.Y)
	return true
end

local function update()
	local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	local match = onTouch() and humanoid ~= nil and humanoid.Health > 0 and CameraController.film == nil
		and not MenuController.isOpen() and not inLobby() and placePad()
	buttons.Shoot.Visible, buttons.Roll.Visible = match, match
	if not match then
		letGo()
		shot.asked, roll.asked = -math.huge, -math.huge
	end
	CameraController.aiming = next(fingers) ~= nil and spread == 0
	local canShoot, canRoll = ready("FireReadyAt"), ready("AbilityReadyAt")
	buttons.Shoot.Icon.GroupTransparency = if canShoot then 0 else DIMMED
	buttons.Roll.Icon.GroupTransparency = if canRoll then 0 else DIMMED

	drive("FireAction", shot, Touch.Early, canShoot)
	drive("RollAction", roll, Touch.RollEarly, canRoll and humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air) -- a roll starts on the ground
end

function TouchController.start()
	gui = me:WaitForChild("PlayerGui"):WaitForChild("TouchControls")
	for _, name in { "Shoot", "Roll" } do buttons[name] = gui:WaitForChild("Pad"):WaitForChild(name) end
	buttons.Shoot.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch or input.UserInputState ~= Enum.UserInputState.Begin then return end
		press(buttons.Shoot, true)
		if shooting == nil then shooting, fingers[input] = input, at(input) end
	end)
	buttons.Shoot.InputEnded:Connect(function(input: InputObject)
		if input ~= shooting then press(buttons.Shoot, false) end
	end)
	gui.Enabled = true
	UserInputService.InputBegan:Connect(began)
	UserInputService.InputChanged:Connect(changed)
	UserInputService.InputEnded:Connect(ended)
	-- Before the camera, so a finger that let go fires where it looked last.
	RunService:BindToRenderStep("RevolverTouch", Enum.RenderPriority.Camera.Value, update)
end

return TouchController
