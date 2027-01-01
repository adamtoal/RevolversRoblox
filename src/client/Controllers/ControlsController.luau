--!strict
-- The keys at the bottom left in a match, for keyboard and controller; nothing on touch screens, nor on a phone with a controller. A key goes down while you press it.
-- Drives the hand-built StarterGui.Controls; the look lives there, the keys in Config/Controls.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Controls = require(Shared:WaitForChild("Config"):WaitForChild("Controls") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Ui = script.Parent.Parent:WaitForChild("Ui")
local PlayerSettings = require(Ui:WaitForChild("PlayerSettings") :: ModuleScript) :: any
local inLobby = require(Ui:WaitForChild("InLobby") :: ModuleScript) :: any

local PHONE_HEIGHT = 560
local PRESS = TweenInfo.new(Controls.Press, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local MOUSE = { [Enum.UserInputType.MouseButton1] = "MouseLeftButton", [Enum.UserInputType.MouseButton3] = "MouseMiddleButton" }

local player = Players.LocalPlayer
local list: any
local faces: { [GuiObject]: { Position: UDim2, Color: Color3 } } = {} -- what goes down in each key, and how it is at rest

local ControlsController = {}

local function press(row: any, down: boolean)
	for _, name in { "Key", "Mouse", "Pad" } do
		local face = row:FindFirstChild(name) and row[name].Face
		if face == nil then continue end
		local rest = faces[face]
		local tinted = if name == "Mouse" then face.Left elseif name == "Pad" then face.Picture else face
		TweenService:Create(face, PRESS, { Position = rest.Position + UDim2.fromOffset(0, if down then Controls.Sink else 0) }):Play()
		TweenService:Create(tinted, PRESS, { [if name == "Pad" then "ImageColor3" else "BackgroundColor3"] = if down then Controls.Pressed else rest.Color }):Play()
	end
end

local function releaseAll()
	for _, row in list:GetChildren() do
		if row:IsA("Frame") then press(row, false) end
	end
end

local function onInput(input: InputObject, down: boolean)
	if down and (not list.Visible or UserInputService:GetFocusedTextBox() ~= nil) then return end
	local key = MOUSE[input.UserInputType] or input.KeyCode.Name
	if key == "Unknown" then return end
	for _, keys in { Controls.Keyboard, Controls.Gamepad } do
		for name, code in keys do
			if code.Name == key then press(list[name], down) end
		end
	end
	local roll = PlayerSettings.get("RollKey")
	if key == roll or (key == "RightControl" and roll == "LeftControl") then press(list.Roll, down) end
end

-- Keys or controller buttons, whichever was used last.
local function writeKeys()
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	for name, code in Controls.Gamepad do
		local row = list[name]
		row.Pad.Visible = gamepad
		if row:FindFirstChild("Mouse") then row.Mouse.Visible = not gamepad else row.Key.Visible = not gamepad end
		row.Label.Position = UDim2.new(0, if gamepad then Controls.LabelAt.Gamepad else Controls.LabelAt.Keyboard, 0.5, 0)
		if gamepad then
			local image = UserInputService:GetImageForKeyCode(code)
			for _, picture in row.Pad.Face:GetChildren() do picture.Image = image end -- the picture and the dark copies that outline it
		end
	end
	list.Jump.Twice.Position = UDim2.new(0, if gamepad then list.Jump.Twice:GetAttribute("Gamepad") else list.Jump.Twice:GetAttribute("Keyboard"), 0.5, 0)
	releaseAll()
end

function ControlsController.start()
	local playerGui = player:WaitForChild("PlayerGui")
	local scoreboard = playerGui:WaitForChild("Scoreboard") :: ScreenGui
	local gui = playerGui:WaitForChild("Controls") :: any
	list = gui:WaitForChild("List")
	for _, row in list:GetChildren() do
		if not row:IsA("Frame") then continue end
		for _, name in { "Key", "Mouse", "Pad" } do
			local face = row:FindFirstChild(name) and row[name].Face
			if face then
				faces[face] = { Position = face.Position, Color = if name == "Mouse" then face.Left.BackgroundColor3 elseif name == "Pad" then face.Picture.ImageColor3 else face.BackgroundColor3 }
			end
		end
	end

	local function resize() list.UIScale.Scale = gui.AbsoluteSize.Y / Controls.ScreenHeight * PlayerSettings.get("HudSize") end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	PlayerSettings.follow("HudSize", resize)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(writeKeys)
	writeKeys()
	PlayerSettings.follow("RollKey", function(key: string) list.Roll.Key.Face.Label.Text = Controls.RollNames[key] or key end)
	UserInputService.InputBegan:Connect(function(input) onInput(input, true) end)
	UserInputService.InputEnded:Connect(function(input) onInput(input, false) end)
	UserInputService.WindowFocusReleased:Connect(releaseAll)

	while true do
		-- Not while the map's name is at the bottom left (before the "Draw!"), nor behind menus: those hide the timer too.
		list.Visible = PlayerSettings.get("ControlsList") and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch and scoreboard.Enabled
			and not (UserInputService.TouchEnabled and gui.AbsoluteSize.Y < PHONE_HEIGHT)
			and player.Team ~= nil and not Round.frozen() and not inLobby()
		task.wait(0.1)
	end
end

return ControlsController
