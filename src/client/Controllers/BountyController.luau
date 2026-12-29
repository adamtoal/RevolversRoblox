--!strict
-- The weekly bounties screen (UI: adamtoal). Drives the hand-built StarterGui.Bounties; the look lives there.
-- Only shows them: ProgressService counts and pays. Which ones a week has: Shared/Bounties. Opened from the lobby HUD.
-- Pictures: a medal's own (Config/Medals), else the attribute with the bounty's Id on StarterGui.Hud.Templates.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Medals = require(Shared:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Bounties = require(Shared:WaitForChild("Bounties") :: ModuleScript)
local buttonFx = require(Client:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local inLobby = require(Client.Ui:WaitForChild("InLobby") :: ModuleScript) :: any

local HIDE = { "Hud", "Scoreboard", "MapVote", "Nameplates" }
local BLUR = 18
local DROP, DROP_STEP = 0.4, 0.09 -- seconds a poster takes to land, and from one to the next
local DROP_FROM, DROP_TURN = 0.12, 7 -- how far above its place it starts (heights of the board), and how much it is turned

local BountyController = {}

local player = Players.LocalPlayer
local gui: any, board: any, blur: BlurEffect, menuInput: InputContext
local hidden: { ScreenGui } = {}
local rest: { [any]: { at: UDim2, turn: number } } = {}

-- "New ones in 3 days", or in hours on the last day.
function BountyController.timeLeft(): string
	local hours = math.ceil(Bounties.left(Workspace:GetServerTimeNow()) / 3600)
	local count, unit = hours, "hour"
	if hours > 24 then count, unit = math.ceil(hours / 24), "day" end
	return `New ones in {count} {unit}{if count == 1 then "" else "s"}`
end

local function picture(id: string): string
	for _, medal in Medals.List do if medal.Id == id then return medal.Image end end
	return (player.PlayerGui :: any).Hud.Templates:GetAttribute(id) or ""
end

local function draw()
	local week, counts = Bounties.read(player)
	if week == nil then return end
	for i, bounty in Bounties.of(week) do
		local poster, count = board["Poster" .. i], math.min(counts[i], bounty.Goal)
		poster.Icon.Image, poster.Label.Text, poster.Reward.Text = picture(bounty.Id), bounty.Text, `+{bounty.XP} XP`
		poster.Bar.Label.Text = `{count} / {bounty.Goal}`
		poster.Bar.Fill.Size, poster.Bar.Fill.Visible = UDim2.fromScale(count / bounty.Goal, 1), count > 0
		poster.Check.Visible = count >= bounty.Goal
	end
end

local function setOpen(open: boolean)
	if open == gui.Enabled then return end
	gui.Enabled, menuInput.Enabled, blur.Enabled = open, open, open
	GuiService.TouchControlsEnabled = not open
	GuiService.SelectedObject = if open and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then board.Close else nil
	if not open then
		for _, other in hidden do other.Enabled = true end
		table.clear(hidden)
		return
	end
	draw()
	for i = 1, 3 do -- pinned up one after another
		local poster = board["Poster" .. i]
		local home = rest[poster]
		poster.Position, poster.Rotation = home.at, home.turn
		if GuiService.ReducedMotionEnabled then continue end
		poster.Position -= UDim2.fromScale(0, DROP_FROM)
		poster.Rotation += DROP_TURN * (if i % 2 == 0 then -1 else 1)
		TweenService:Create(poster, TweenInfo.new(DROP, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, (i - 1) * DROP_STEP), { Position = home.at, Rotation = home.turn }):Play()
	end
end

function BountyController.open()
	if inLobby() and Bounties.read(player) ~= nil then setOpen(true) end
end

local function render()
	if not gui.Enabled then return end
	if not inLobby() then -- a match began
		setOpen(false)
		return
	end
	for _, name in HIDE do
		local other = player.PlayerGui:FindFirstChild(name)
		if other and other:IsA("ScreenGui") and other.Enabled then
			other.Enabled = false
			if not table.find(hidden, other) then table.insert(hidden, other) end
		end
	end
	board.Time.Text = BountyController.timeLeft()
	UserInputService.MouseBehavior, UserInputService.MouseIconEnabled = Enum.MouseBehavior.Default, true
end

local function buildInput()
	local K = Enum.KeyCode
	menuInput = Instance.new("InputContext")
	menuInput.Name, menuInput.Priority, menuInput.Sink, menuInput.Enabled = "BountiesMenu", 5050, true, false
	local function action(name: string, keys: { Enum.KeyCode }): InputAction
		local new = Instance.new("InputAction")
		new.Name, new.Type = name, Enum.InputActionType.Bool
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode, binding.Parent = key, new
		end
		new.Parent = menuInput
		return new
	end
	-- While it is open this swallows the gameplay keys and the other menus' keys.
	action("Block", { K.W, K.A, K.S, K.D, K.Up, K.Down, K.Left, K.Right, K.Space, K.LeftControl, K.LeftShift, K.Q, K.E, K.C, K.L, K.K, K.N, K.V, K.MouseLeftButton, K.ButtonR2, K.ButtonL2 })
	action("Close", { K.ButtonB }).Pressed:Connect(function() setOpen(false) end)
	menuInput.Parent = ReplicatedStorage
end

function BountyController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("Bounties")
	board = gui:WaitForChild("Canvas"):WaitForChild("Board")
	player.PlayerGui:WaitForChild("Hud"):WaitForChild("Templates")
	for i = 1, 3 do
		local poster = board:WaitForChild("Poster" .. i)
		rest[poster] = { at = poster.Position, turn = poster.Rotation }
	end
	blur = Instance.new("BlurEffect")
	blur.Name, blur.Size, blur.Enabled, blur.Parent = "BountiesBlur", BLUR, false, Lighting
	buildInput()
	buttonFx(board.Close, function() setOpen(false) end)
	player:GetAttributeChangedSignal("Bounties"):Connect(function() if gui.Enabled then draw() end end)
	RunService:BindToRenderStep("Bounties", Enum.RenderPriority.Camera.Value + 3, render)
end

return BountyController
