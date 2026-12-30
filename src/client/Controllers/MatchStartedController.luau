--!strict
-- A match started without you because you were in a menu: a sign drops down over it and swings, with the map's card of the vote and a
-- Join button (hand-built StarterGui.MatchStarted, numbers in Config/UiMotion.Started). It goes away with its X, with the menu,
-- or by itself, but not while the mouse is on it, and it waits until a case that is being opened shows its prize.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = (require(Shared:WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any).Started
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local buttonFx = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local UiSounds = require(script.Parent.Parent.Ui:WaitForChild("UiSounds") :: ModuleScript) :: any
local CaseController = require(script.Parent:WaitForChild("CaseController") :: ModuleScript) :: any
local LoadoutController = require(script.Parent:WaitForChild("LoadoutController") :: ModuleScript) :: any
local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript)
local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript) :: any

local HIDDEN = -0.75 -- of the screen: the sign and its swing are above the edge
local SETTLE = 0.15 -- seconds without a menu that count as closed: going from one to the next isn't

local MatchStartedController = {}

function MatchStartedController.start()
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("MatchStarted") :: any
	local round = ReplicatedStorage:WaitForChild("Round")
	local swing = gui:WaitForChild("Canvas"):WaitForChild("Swing")
	local board = swing:WaitForChild("Board")
	local since, leaving = 0, nil :: number? -- when it came, when it began to go
	local menuAt = 0 -- when a menu was last open

	local function out(): boolean return player:GetAttribute("SittingOut") == true and Round.state() == "Playing" end
	local function over(): boolean
		local mouse = (player :: any):GetMouse()
		local at, size = board.AbsolutePosition, board.AbsoluteSize
		return mouse.X > at.X and mouse.Y > at.Y and mouse.X < at.X + size.X and mouse.Y < at.Y + size.Y
	end
	local function fill()
		local map = round:GetAttribute("Map")
		local about = (ReplicatedStorage :: any).Assets.MapCards:FindFirstChild(map)
		board.Card.Label.Text = about and about:GetAttribute("DisplayName") or map
		board.Card.Picture.Image = about and about:GetAttribute("Icon") or ""
		for _, tag in board.Card.Modes:GetChildren() do tag.Visible = tag.Name == Round.mode() end
	end

	round:GetAttributeChangedSignal("State"):Connect(function()
		if not out() or not MenuController.isOpen() then return end
		while CaseController.busy() do task.wait(0.1) end
		if not out() or not MenuController.isOpen() then return end
		fill()
		since, leaving, gui.Enabled = os.clock(), nil, true
		UiSounds.play("MatchStarted")
	end)

	buttonFx(board.Close, function() leaving = leaving or os.clock() end) -- only the sign; the menu stays
	board.Join:SetAttribute("OwnSound", true)
	buttonFx(board.Join, function()
		if leaving then return end
		leaving = os.clock()
		UiSounds.play("Join")
		Remotes.get("Play"):FireServer()
		-- The other menus close by themselves in a match.
		CaseController.quit()
		LoadoutController.closeMenu()
		SettingsController.close()
	end)

	RunService.PreRender:Connect(function()
		if not gui.Enabled then return end
		local now = os.clock()
		local time = now - since
		if MenuController.isOpen() then menuAt = now end
		if leaving == nil and (not out() or now - menuAt > SETTLE or time > Config.Stay and not over()) then leaving = now end
		local gone = if leaving then (now - leaving) / Config.Out else 0
		if gone >= 1 then
			gui.Enabled = false
			return
		end
		if GuiService.ReducedMotionEnabled then return end
		local shown = TweenService:GetValue(math.min(time / Config.In, 1), Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		swing.Position = UDim2.fromScale(0.5, HIDDEN * (1 - shown + gone ^ 2))
		swing.Rotation = Config.Swing * math.exp(-time * Config.Calm) * math.sin(time * Config.Speed)
	end)
end

return MatchStartedController
