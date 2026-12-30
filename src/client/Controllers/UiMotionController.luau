--!strict
-- Menus that drop in or deal their cards, buttons without a Top that give way, and the lobby's floating buttons (Config/UiMotion, Ui/Juice).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Configs = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Config = require(Configs:WaitForChild("UiMotion") :: ModuleScript) :: any
local Sounds = require(Configs:WaitForChild("UiSounds") :: ModuleScript) :: any
local Juice = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Juice") :: ModuleScript) :: any

local BuyMoment = require(script.Parent.Parent.Ui:WaitForChild("BuyMoment") :: ModuleScript) :: any
local Metal = require(script.Parent.Parent.Ui:WaitForChild("Metal") :: ModuleScript) :: any
local StarsMoment = require(script.Parent.Parent.Ui:WaitForChild("StarsMoment") :: ModuleScript) :: any

local UiMotionController = {}

local screen: any

local function find(from: Instance, path: string): any
	local object: Instance? = from
	for name in path:gmatch("[^.]+") do object = object and object:FindFirstChild(name) end
	return object
end

local function shown(object: any): boolean
	while object and object ~= screen do
		if object:IsA("GuiObject") and not object.Visible or object:IsA("ScreenGui") and not object.Enabled then return false end
		object = object.Parent
	end
	return object ~= nil
end

local function open(menu: { Move: string, Cards: string? })
	local board = find(screen, menu.Move)
	if board == nil or not shown(board) then return end
	local list = if menu.Cards then find(board, menu.Cards) else nil
	if list == nil or not shown(list) or Juice.pick("Menu", { "Drop", "Deal" }) == "Drop" then
		Juice.drop(board, board:FindFirstChildWhichIsA("ScrollingFrame", true) == nil)
		return
	end
	local cards = {}
	for _, card in list:GetChildren() do if card:IsA("GuiObject") then table.insert(cards, card) end end
	Juice.cards(cards, list, "Deal")
	Juice.rise(board)
end

local function addMenu(context: Instance)
	local menu = Config.Menus[context.Name]
	if menu == nil or not context:IsA("InputContext") then return end
	context:GetPropertyChangedSignal("Enabled"):Connect(function()
		task.defer(function() -- once it is filled in, but before it is seen
			if context.Enabled then open(menu) end
		end)
	end)
end

local function addButton(button: Instance)
	if not button:IsA("GuiButton") or Sounds.None[button.Name] or button:FindFirstChild("Top") then return end
	local gui = button:FindFirstAncestorWhichIsA("ScreenGui")
	if gui == nil or not Config.Flat[gui.Name] then return end
	button.Activated:Connect(function()
		if button.AbsoluteSize.X < Config.FlatWidest * screen.Juice.AbsoluteSize.Y / 900 then Juice.nudge(button) end
	end)
end

local function floatLobby(hud: any)
	local icons = {}
	for _, button in hud.Root.Bar:GetChildren() do
		if button:IsA("GuiButton") and button.Visible then table.insert(icons, button.Icon) end
	end
	table.sort(icons, function(a, b) return a.Parent.Position.X.Scale < b.Parent.Position.X.Scale end)
	local homes = {}
	for _, icon in icons do
		homes[icon] = icon.Position
		icon.Rotation = Config.FloatTurn
	end
	local glintAt = os.clock() + Config.GlintEvery
	RunService.PreRender:Connect(function()
		if not hud.Enabled or not hud.Root.Visible or GuiService.ReducedMotionEnabled then return end
		local now, k = os.clock(), hud.AbsoluteSize.Y / 900
		for i, icon in icons do
			icon.Position = homes[icon] + UDim2.fromScale(0, math.sin(now * Config.FloatSpeed + i * 0.9) * Config.Float * k / icon.Parent.AbsoluteSize.Y) -- an Offset is whole pixels
		end
		if now < glintAt then return end
		glintAt = now + Config.GlintEvery
		for i, icon in icons do
			task.delay(i * Config.GlintStep, function() if hud.Enabled and hud.Root.Visible then Juice.glint(icon) end end)
		end
	end)
end

function UiMotionController.start()
	screen = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen.DescendantAdded:Connect(function(object) if object:IsA("GuiButton") then task.defer(addButton, object) end end)
	for _, object in screen:GetDescendants() do addButton(object) end
	ReplicatedStorage.ChildAdded:Connect(addMenu)
	for _, object in ReplicatedStorage:GetChildren() do addMenu(object) end
	local hud = screen:WaitForChild("Hud")
	hud:WaitForChild("Root"):WaitForChild("Bar"):WaitForChild("Loadout"):WaitForChild("Icon")
	floatLobby(hud)
	for path, glint in Config.Metal do
		local label = find(screen, path)
		if label then Metal.dress(label, "Gold", glint) else warn(`[UiMotionController] no {path}`) end
	end
	StarsMoment.start()
	BuyMoment.start()
end

return UiMotionController
