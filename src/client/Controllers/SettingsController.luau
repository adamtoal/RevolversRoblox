--!strict
-- The Settings menu (UI: adamtoal): five tabs of sliders, switches, choices and the roll key, a window that shows what they do
-- (Ui/SettingsWindow), and codes. Drives the hand-built StarterGui.Settings; the look lives there. A row is named after its setting;
-- what is in it (Track, Switch, Pick1...) says what kind it is. What the settings do is up to the screens that follow them (Ui/PlayerSettings).
-- Opens from the lobby HUD, the top bar and the P key (in first person the mouse can't reach the top bar). A match goes on behind it.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Codes = require(Shared:WaitForChild("Config"):WaitForChild("Codes") :: ModuleScript)
local Settings = require(Shared:WaitForChild("Config"):WaitForChild("Settings") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Ui = (script.Parent :: any).Parent:WaitForChild("Ui")
local Graphics = require(Ui:WaitForChild("Graphics") :: ModuleScript) :: any
local PlayerSettings = require(Ui:WaitForChild("PlayerSettings") :: ModuleScript) :: any
local CrosshairShape = require(Ui:WaitForChild("CrosshairShape") :: ModuleScript) :: any
local SettingsWindow = require(Ui:WaitForChild("SettingsWindow") :: ModuleScript) :: any
local UiSounds = require(Ui:WaitForChild("UiSounds") :: ModuleScript) :: any
local buttonFx = require(Ui:WaitForChild("ButtonFx") :: ModuleScript) :: any

local OPEN_KEY = Enum.KeyCode.P
local TAKEN_TIME = 1.3 -- seconds the roll key says a key can't be used
local ON, OFF = ColorSequence.new(Color3.fromHex("3fae2a"), Color3.fromHex("74dc4c")), ColorSequence.new(Color3.fromHex("56606e"), Color3.fromHex("8a94a3"))
local KNOB_IN = 18 / 74 -- of a switch: from its edge to the middle of its knob
local FADED = 0.55 -- see-through part of a slider whose switch is off
local WORKED, FAILED = Color3.fromHex("8df06a"), Color3.fromHex("ff9a8a") -- what a code answered
local PICKED, UNPICKED = Color3.fromHex("ffc23a"), Color3.fromHex("2a1409") -- ring around a colour
local TABS = { "Controls", "Crosshair", "Screen", "Players", "Sound" } -- each has Tabs[name] and Plate[name .. "Page"]
local PREVIEW, PREVIEW_ROOM = 3, 66 -- the big crosshair: times its real size, or what fits (design pixels from the middle)
local BOARD_HEIGHT = 800 -- of the design

local SettingsController = {}

local player = Players.LocalPlayer
local gui: any, board: any, codes: any
local menuInput: InputContext
local openTab = TABS[1]
local listening = false -- waiting for a new roll key

local function percent(value: number): string return `{math.round(value * 100)}%` end
local function pixels(value: number): string return tostring(value) end
local WRITE: { [string]: (number) -> string } = {
	Sensitivity = function(value) return string.format("%.2f", value) end,
	FieldOfView = pixels, CrosshairSize = pixels, CrosshairGap = pixels, CrosshairThickness = pixels,
	HudSize = percent, Music = percent, Effects = percent, Gunshots = percent, MenuSounds = percent,
}

-- Something else fills the screen: no menu on top of it.
local function blocked(): boolean
	local menus = player.PlayerGui :: any
	return menus.WinnerScreen.Enabled or menus.Loadout.Menu.Visible or not menus.Hud.Enabled
end

local function row(name: string): any
	return board.Plate:FindFirstChild(name, true)
end

-- The number next to a slider, or "Off".
local function showValue(name: string)
	row(name).Value.Text = if PlayerSettings.get(name .. "On") == false then "Off" else WRITE[name](PlayerSettings.get(name))
end

local function showKey(text: string?)
	row("RollKey").Key.Top.Label.Text = text or Settings.RollKeys[PlayerSettings.get("RollKey")]
end

-- With a controller the first thing of the tab is selected.
local function selectFirst()
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then return end
	local first: any = nil
	for _, line in board.Plate[openTab .. "Page"]:GetChildren() do
		if line:IsA("Frame") and line.Visible and line.LayoutOrder > 0 and (first == nil or line.LayoutOrder < first.LayoutOrder) then first = line end
	end
	GuiService.SelectedObject = first:FindFirstChild("Hit") or first:FindFirstChild("Switch") or first:FindFirstChild("Pick1")
end

local function showTab(name: string)
	openTab, listening = name, false
	showKey()
	for _, tab in TABS do
		local open = tab == name
		board.Plate[tab .. "Page"].Visible = open
		local button, like = board.Tabs[tab], if open then board.Codes else board.Reset -- gold, or plain wood
		button.BackgroundColor3, button.Top.Rim.BackgroundColor3 = like.BackgroundColor3, like.Top.Rim.BackgroundColor3
		button.Top.Face.UIGradient.Color = like.Top.Face.UIGradient.Color
	end
	SettingsWindow.tab(name)
end

-- Controller: the next or the previous tab.
local function turnTab(way: number)
	if not board.Visible then return end
	showTab(TABS[(table.find(TABS, openTab) :: number - 1 + way) % #TABS + 1])
	selectFirst()
end

local function setOpen(open: boolean)
	if open == gui.Enabled or (open and blocked()) then return end
	gui.Enabled, menuInput.Enabled = open, open
	board.Visible, codes.Visible, listening = true, false, false
	showKey()
	GuiService.TouchControlsEnabled = not open
	SettingsWindow.open(open)
	GuiService.SelectedObject = nil
	if open then selectFirst() end
end

function SettingsController.toggle() setOpen(not gui.Enabled) end
function SettingsController.close() setOpen(false) end

local function buildSlider(name: string)
	local range, line = Settings.Ranges[name], row(name)
	local track, hit = line.Track, line.Hit
	local dragging: InputObject? = nil
	local function drag(x: number)
		local k = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		PlayerSettings.set(name, range.Min + k * (range.Max - range.Min))
	end
	hit.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			drag(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then drag(input.Position.X) end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = nil end
	end)
	-- Controller: left and right move the selected slider.
	hit.NextSelectionLeft, hit.NextSelectionRight = hit, hit
	UserInputService.InputBegan:Connect(function(input)
		if GuiService.SelectedObject ~= hit then return end
		local way = if input.KeyCode == Enum.KeyCode.DPadLeft then -1 elseif input.KeyCode == Enum.KeyCode.DPadRight then 1 else 0
		if way ~= 0 then PlayerSettings.set(name, PlayerSettings.get(name) + way * range.Step * (if name == "FieldOfView" then 5 else 1)) end
	end)

	PlayerSettings.follow(name, function(value: number)
		local k = (value - range.Min) / (range.Max - range.Min)
		track.Fill.Size, track.Fill.Visible = UDim2.fromScale(k, 1), k > 0.02
		track.Knob.Position = UDim2.fromScale(k, 0.5)
		showValue(name)
	end)
end

-- setting: true or false. The row's slider, if it has one, fades while it is off.
local function buildSwitch(line: any, setting: string)
	local switch = line.Switch
	switch.Activated:Connect(function() PlayerSettings.set(setting, not PlayerSettings.get(setting)) end)
	PlayerSettings.follow(setting, function(on: boolean)
		switch.UIGradient.Color = if on then ON else OFF
		switch.Knob.Position = UDim2.fromScale(if on then 1 - KNOB_IN else KNOB_IN, 0.5)
		if line:FindFirstChild("Track") then
			local see = if on then 0 else FADED
			line.Label.TextTransparency, line.Value.TextTransparency, line.Track.Fill.BackgroundTransparency = see, see, see
			showValue(line.Name)
		end
	end)
end

-- One of several: colours get a ring, buttons turn green. Pick1, Pick2... are the setting's numbers.
local function buildPicks(line: any, setting: string)
	local range = Settings.Ranges[setting]
	for i = range.Min, range.Max do
		line["Pick" .. i].Activated:Connect(function() PlayerSettings.set(setting, i) end)
	end
	PlayerSettings.follow(setting, function(picked: number)
		for i = range.Min, range.Max do
			local button = line["Pick" .. i]
			if button:FindFirstChild("Label") then button.UIGradient.Color = if i == picked then ON else OFF else button.UIStroke.Color = if i == picked then PICKED else UNPICKED end
		end
	end)
end

-- The crosshair, big, over its own rows.
local function buildPreview()
	local preview = row("Preview")
	local scale = Instance.new("UIScale")
	scale.Parent = preview.Middle
	local draw = CrosshairShape(preview.Middle)
	local function again()
		local reach = PlayerSettings.get("CrosshairSize") + PlayerSettings.get("CrosshairGap") + PlayerSettings.get("CrosshairThickness")
		scale.Scale = math.min(PREVIEW, PREVIEW_ROOM / reach) * board.AbsoluteSize.Y / BOARD_HEIGHT
		draw(0)
	end
	for _, name in { "Crosshair", "CrosshairShape", "CrosshairSize", "CrosshairGap", "CrosshairThickness", "CrosshairOutline" } do PlayerSettings.follow(name, again) end
	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(again)
end

local function buildRollKey()
	local tries = 0
	buttonFx(row("RollKey").Key, function()
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then return end -- always B there
		listening = true
		showKey("Press a key")
	end)
	UserInputService.InputBegan:Connect(function(input)
		if not listening or not gui.Enabled then return end
		local key = if input.UserInputType == Enum.UserInputType.MouseButton3 then "MouseMiddleButton" elseif input.UserInputType == Enum.UserInputType.Keyboard then input.KeyCode.Name else nil
		if key == nil then return end
		tries += 1
		local mine = tries
		if Settings.RollKeys[key] then
			listening = false
			PlayerSettings.set("RollKey", key)
			showKey()
		else
			showKey("Can't use that")
			task.delay(TAKEN_TIME, function()
				if listening and mine == tries then showKey("Press a key") end
			end)
		end
	end)
	PlayerSettings.follow("RollKey", function() showKey() end)
end

-- With fingers there are no keys; the other rows close up.
local function fitTouch()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	row("RollKey").Visible, row("ControlsList").Visible = not touch, not touch
end

local function buildCodes()
	local box, answer = codes.Plate.Box, codes.Answer
	local asked = -math.huge
	local hint, plain = answer.Text, answer.TextColor3
	local function say(text: string, color: Color3) answer.Text, answer.TextColor3 = text, color end
	local function send()
		if box.Text:gsub("%s", "") == "" or os.clock() - asked < Codes.Cooldown + 0.1 then return end -- the server ignores faster tries
		asked = os.clock()
		say("Checking...", plain)
		Remotes.get("RedeemCode"):FireServer(box.Text)
	end
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if utf8.len(box.Text) == nil or #box.Text > Codes.MaxLength then box.Text = box.Text:sub(1, Codes.MaxLength) end
	end)
	box.FocusLost:Connect(function(enter: boolean) if enter then send() end end)
	buttonFx(board.Codes, function()
		listening = false
		board.Visible, codes.Visible = false, true
		box.Text = ""
		say(hint, plain)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = box else box:CaptureFocus() end
	end)
	buttonFx(codes.Back, function() board.Visible, codes.Visible = true, false end)
	buttonFx(codes.Redeem, send)
	Remotes.get("CodeResult").OnClientEvent:Connect(function(worked: boolean, message: string)
		say(message, if worked then WORKED else FAILED)
		UiSounds.play(if worked then "Reward" else "TooFew")
		if worked then box.Text = "" end
	end)
end

local function newAction(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local action = Instance.new("InputAction")
	action.Name, action.Type = name, Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode, binding.Parent = key, action
	end
	action.Parent = context
	return action
end

local function buildInput()
	local always = Instance.new("InputContext")
	always.Name = "SettingsKey"
	newAction(always, "Toggle", { OPEN_KEY }).Pressed:Connect(function()
		if not listening and UserInputService:GetFocusedTextBox() == nil then SettingsController.toggle() end
	end)
	always.Parent = ReplicatedStorage

	-- While the menu is open this swallows the gameplay keys, so you don't shoot, walk or roll behind it.
	menuInput = Instance.new("InputContext")
	menuInput.Name, menuInput.Priority, menuInput.Sink, menuInput.Enabled = "SettingsMenu", 5000, true, false
	local K = Enum.KeyCode
	local block = { K.W, K.A, K.S, K.D, K.Up, K.Down, K.Left, K.Right, K.Space, K.RightControl, K.MouseLeftButton, K.ButtonR2, K.ButtonL2 }
	for name in Settings.RollKeys do table.insert(block, (K :: any)[name]) end
	newAction(menuInput, "Block", block)
	newAction(menuInput, "Close", { K.ButtonB }).Pressed:Connect(function() setOpen(false) end)
	newAction(menuInput, "LastTab", { K.ButtonL1 }).Pressed:Connect(function() turnTab(-1) end)
	newAction(menuInput, "NextTab", { K.ButtonR1 }).Pressed:Connect(function() turnTab(1) end)
	menuInput.Parent = ReplicatedStorage
end

function SettingsController.start()
	local playerGui = player:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("Settings")
	local sign = gui:WaitForChild("Root"):WaitForChild("Sign")
	board, codes = sign:WaitForChild("Board"), sign:WaitForChild("Codes")
	playerGui:WaitForChild("WinnerScreen")
	playerGui:WaitForChild("Loadout"):WaitForChild("Menu")
	playerGui:WaitForChild("Hud")

	buildInput()
	SettingsWindow.start(board:WaitForChild("Window"))
	for _, tab in TABS do
		for _, line in board.Plate[tab .. "Page"]:GetChildren() do
			if line:FindFirstChild("Track") then buildSlider(line.Name) end
			if line:FindFirstChild("Switch") then buildSwitch(line, if line:FindFirstChild("Track") then line.Name .. "On" else line.Name) end
			if line:FindFirstChild("Pick1") then buildPicks(line, if line.Name == "Graphics" then Graphics.Setting else line.Name) end
		end
		buttonFx(board.Tabs[tab], function() showTab(tab) end)
	end
	buildPreview()
	showTab(openTab)
	buildRollKey()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fitTouch)
	fitTouch()
	buildCodes()

	buttonFx(board.Close, function() setOpen(false) end)
	buttonFx(board.Reset, function()
		listening = false
		for name, value in Settings.Defaults do PlayerSettings.set(name, value) end
		showKey()
	end)

	-- After CameraController, which locks and hides the mouse.
	RunService:BindToRenderStep("Settings", Enum.RenderPriority.Camera.Value + 4, function()
		if not gui.Enabled then return end
		if blocked() then
			setOpen(false)
			return
		end
		UserInputService.MouseBehavior, UserInputService.MouseIconEnabled = Enum.MouseBehavior.Default, true
	end)
end

return SettingsController
