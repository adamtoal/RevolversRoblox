--!strict
-- The owner's admin menu: a button in the top bar and the panel it opens (hand-built ServerStorage.AdminMenu, sent by
-- AdminService). For everyone else this does nothing, and the server refuses the remotes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local isAdmin = require(Shared:WaitForChild("Admin") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local Client = script.Parent.Parent
local Icon = require(Client:WaitForChild("Packages"):WaitForChild("TopbarPlus") :: ModuleScript) :: any
local buttonFx = require(Client:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local keyBadge = require(Client:WaitForChild("Ui"):WaitForChild("KeyBadge") :: ModuleScript) :: any
local CaseController = require(script.Parent:WaitForChild("CaseController") :: ModuleScript) :: any

local STAR = "rbxassetid://71979648450119"
local KEY = Enum.KeyCode.O -- also opens it: in first person the mouse is locked and can't reach the top bar
local ORDER = 4 -- after Settings and Shop
local PHONE_HEIGHT = 560
local SURE_TIME = 3 -- seconds to press again
local SAID_TIME = 1.2 -- seconds a button shows what it did

local AdminController = {}

function AdminController.start()
	local player = Players.LocalPlayer
	if not isAdmin(player) then return end
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("AdminMenu") :: any
	local board = gui.Board

	local icon = Icon.new():setName("Admin"):setLabel("Admin"):setImage(STAR):setOrder(ORDER):align("Left"):bindToggleKey(KEY)
	keyBadge(icon, KEY)
	icon:bindEvent("selected", function() gui.Enabled = true end)
	icon:bindEvent("deselected", function() gui.Enabled = false end)
	local round = ReplicatedStorage:WaitForChild("Round")
	local function label() -- only the star during a match, on a phone not even that: the score needs the room
		local state = round:GetAttribute("State")
		local match = state == "Playing" or state == "Ended"
		icon:setLabel(if match then "" else "Admin")
		icon:setEnabled(not match or (Workspace.CurrentCamera :: Camera).ViewportSize.Y >= PHONE_HEIGHT)
	end
	round:GetAttributeChangedSignal("State"):Connect(label)
	label()
	RunService:BindToRenderStep("AdminMenu", Enum.RenderPriority.Camera.Value + 4, function() -- after CameraController, which locks and hides the mouse
		if gui.Enabled then UserInputService.MouseBehavior, UserInputService.MouseIconEnabled = Enum.MouseBehavior.Default, true end
	end)
	buttonFx(board.Close, function() icon:deselect() end)

	local turns: { [any]: number } = {}
	-- Shows something on a button for a moment.
	local function say(button: any, text: string, time: number)
		local label = button.Top.Label
		if button:GetAttribute("Text") == nil then button:SetAttribute("Text", label.Text) end
		label.Text = text
		turns[button] = (turns[button] or 0) + 1
		local turn = turns[button]
		task.delay(time, function()
			if turns[button] == turn then label.Text = button:GetAttribute("Text") end
		end)
	end

	buttonFx(board.Cases.Give, function()
		Remotes.get("GiveCases"):FireServer()
		say(board.Cases.Give, "Done!", SAID_TIME)
	end)
	local sureUntil = 0
	buttonFx(board.Cases.Forget, function()
		if os.clock() < sureUntil then
			sureUntil = 0
			Remotes.get("ResetCases"):FireServer()
			say(board.Cases.Forget, "Done!", SAID_TIME)
		else
			sureUntil = os.clock() + SURE_TIME
			say(board.Cases.Forget, "Sure? Press again", SURE_TIME)
		end
	end)

	for _, rarity in { "Rare", "Epic", "Legendary" } do
		buttonFx(board.Openings[rarity], function()
			icon:deselect()
			CaseController.previewNext(rarity)
		end)
	end
	buttonFx(board.Openings.Models, function()
		icon:deselect()
		CaseController.previewNext("Models")
	end)

	buttonFx(board.Bots.Fill, function()
		Remotes.get("SetBots"):FireServer("Fill")
		say(board.Bots.Fill, "Done!", SAID_TIME)
	end)
	buttonFx(board.Bots.None, function()
		Remotes.get("SetBots"):FireServer(0)
		say(board.Bots.None, "Done!", SAID_TIME)
	end)
	local paths = false
	buttonFx(board.Bots.Paths, function()
		paths = not paths
		Remotes.get("SetBots"):FireServer(if paths then "ShowPaths" else "HidePaths")
		board.Bots.Paths.Top.Label.Text = if paths then "Hide paths" else "Show paths"
	end)
end

return AdminController
