--!strict
-- Gives every button in PlayerGui its hover and click, and every menu the sound of opening and closing (Config/UiSounds).
-- New buttons get them by themselves. Buying, rewards and "too few Stars" are played where they happen (UiSounds.play).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiSounds") :: ModuleScript) :: any
local Client = script.Parent.Parent
local UiSounds = require(Client:WaitForChild("Ui"):WaitForChild("UiSounds") :: ModuleScript) :: any
local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript) :: any

local UiSoundController = {}

local screen: PlayerGui

-- MouseEnter also comes for a button behind an open menu.
local function onTop(button: GuiButton): boolean
	local at = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	for _, object in screen:GetGuiObjectsAtPosition(at.X, at.Y) do
		if object:IsA("GuiButton") then return object == button end
	end
	return false
end

local function addButton(button: Instance)
	if not button:IsA("GuiButton") or Config.None[button.Name] then return end
	button.MouseEnter:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and onTop(button) then UiSounds.play("Hover") end
	end)
	button.Activated:Connect(function()
		if button:GetAttribute("OwnSound") then return end
		UiSounds.play(if Config.Closes[button.Name] then "Close" else "Click")
	end)
end

local function addMenu(context: Instance)
	local name = Config.Menus[context.Name]
	if name == nil or not context:IsA("InputContext") then return end
	context:GetPropertyChangedSignal("Enabled"):Connect(function()
		task.wait() -- it is still being filled in
		if context.Enabled then
			local rewards = if name == "Rewards" then (screen :: any).LevelRewards else nil
			if rewards and rewards.Moment.Visible then return end -- something was unlocked: that has its own
			UiSounds.play(if rewards and rewards.Menu.Canvas.Challenges.Visible then "Challenges" else name)
		elseif not MenuController.isOpen() and UiSounds.since("Click", "Close", "Join") > Config.CloseWait then
			UiSounds.play("Close") -- closed with a key
		end
	end)
end

function UiSoundController.start()
	local player = Players.LocalPlayer
	screen = player:WaitForChild("PlayerGui") :: PlayerGui
	UiSounds.load()
	screen.DescendantAdded:Connect(addButton)
	for _, item in screen:GetDescendants() do addButton(item) end
	ReplicatedStorage.ChildAdded:Connect(addMenu)
	for _, item in ReplicatedStorage:GetChildren() do addMenu(item) end

	-- A controller moves from one button to the next.
	local selected: GuiObject? = nil
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local now = GuiService.SelectedObject
		if selected and now and now ~= selected then UiSounds.play("Hover") end
		selected = now
	end)
	player.AttributeChanged:Connect(function(name: string)
		if name:sub(1, 8) == "Equipped" and MenuController.isOpen() then UiSounds.play("Equip") end
	end)
end

return UiSoundController
