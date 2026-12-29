--!strict
-- The daily punch card (UI: adamtoal): one punch each day for the next reward on the card. Drives the hand-built StarterGui.PunchCard; the look lives there.
-- A missed day loses nothing: the card waits. After the last day a new one starts. The server (CaseService) decides;
-- this shows the player attributes PunchDay and Punches (Config/Progress). Opened from the lobby HUD.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cases = require(Shared:WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any
local Progress = require(Shared.Config:WaitForChild("Progress") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local CaseSounds = require(Client:WaitForChild("Ui"):WaitForChild("CaseSounds") :: ModuleScript) :: any
local buttonFx = require(Client.Ui:WaitForChild("ButtonFx") :: ModuleScript) :: any
local lobbyScreen = require(Client.Ui:WaitForChild("LobbyScreen") :: ModuleScript) :: any

local DAY = Progress.DaySeconds
local CARD = Progress.PunchCard
local ANSWER_WAIT = 5 -- seconds to wait for the server
local TELL_TIME = 4 -- seconds the reward stays in the bar below
local STAMP = TweenInfo.new(0.22, Enum.EasingStyle.Back)
local STAMP_FROM = 2.4 -- size the check comes down from
local BUMP = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
local BREATHE, BREATHE_SPEED = 0.05, 4 -- the reward of today grows and shrinks a little

local PunchCardController = {}

local player = Players.LocalPlayer
type Card = { days: { any }, info: any, idle: string? } -- idle: what info says while today's punch waits; nil = which reward it gives

local gui: any
local open: () -> boolean
local own: Card -- of the full-size screen
local cards: { Card } = {} -- the full-size one and the one on the Challenges page
local asking = false
local told, toldAt = "", -math.huge

function PunchCardController.ready(): boolean
	local last = player:GetAttribute("PunchDay")
	return last ~= nil and last < Workspace:GetServerTimeNow() // DAY
end

-- Until the next day (UTC): a new punch and new daily quests.
function PunchCardController.timeLeft(): string
	local rest = DAY - math.floor(Workspace:GetServerTimeNow()) % DAY
	return string.format("%02d:%02d:%02d", rest // 3600, rest // 60 % 60, rest % 60)
end

local function rewardText(reward: any): string
	if reward.Stars then return `{reward.Stars} Stars` end
	return if reward.Cases == 1 then "1 case" else `{reward.Cases} cases`
end

-- How many days are punched on the card to show: a full one makes room for the next once a new day begins.
local function punched(): number
	local punches = player:GetAttribute("Punches") or 0
	return if punches >= #CARD and PunchCardController.ready() then 0 else punches
end

function PunchCardController.draw()
	local done, ready = punched(), PunchCardController.ready()
	local breath = if GuiService.ReducedMotionEnabled then 0 else BREATHE * math.sin(os.clock() * BREATHE_SPEED)
	for _, card in cards do
		for i, day in card.days do
			local now = ready and i == done + 1
			day.Now.Enabled, day.Other.Enabled = now, not now
			day.Ring.Visible, day.Check.Visible = now, i <= done
			day.Icon.UIScale.Scale = if now then 1 + breath else 1
		end
		card.info.Text = if os.clock() - toldAt < TELL_TIME then told
			elseif ready then card.idle or `Punch day {done + 1} to get <font color="#ffd658">{rewardText(CARD[done + 1])}</font>`
			else `Next punch in <font color="#ffd658">{PunchCardController.timeLeft()}</font>`
	end
end

local function press(i: number, day: any)
	if asking or not PunchCardController.ready() or i ~= punched() + 1 then return end
	asking = true
	Remotes.get("PunchCard"):FireServer()
	local asked = os.clock()
	while PunchCardController.ready() and os.clock() - asked < ANSWER_WAIT do task.wait() end
	asking = false
	toldAt = os.clock()
	if PunchCardController.ready() then
		told = "That didn't work. Try again"
		return
	end
	local reward = CARD[i]
	told = `You got <font color="#ffd658">{rewardText(reward)}</font>!{if reward.Cases then ` Open {if reward.Cases == 1 then "it" else "them"} in Cases` else ""}`
	PunchCardController.draw()
	CaseSounds.play("Tab")
	if GuiService.ReducedMotionEnabled then return end
	day.Check.UIScale.Scale = STAMP_FROM
	TweenService:Create(day.Check.UIScale, STAMP, { Scale = 1 }):Play()
	TweenService:Create(day.UIScale, BUMP, { Scale = 0.95 }):Play()
end

function PunchCardController.open()
	if player:GetAttribute("PunchDay") == nil or not open() then return end
	toldAt = -math.huge
	if GuiService.SelectedObject then GuiService.SelectedObject = own.days[math.min(punched() + 1, #CARD)] end
	PunchCardController.draw()
end

-- Puts the seven days on a board; from then on they are drawn and can be punched there too.
function PunchCardController.attach(board: any, templates: any, info: any, idle: string?): Card
	local card: Card = { days = {}, info = info, idle = idle }
	local step = templates.Day:GetAttribute("Step") :: Vector2
	for i, reward in CARD do
		local day = (if i == #CARD then templates.Last else templates.Day):Clone()
		day.Name, day.Visible, day.LayoutOrder = `Day{i}`, true, i
		if i < #CARD then day.Position += UDim2.fromScale((i - 1) % 3 * step.X, (i - 1) // 3 * step.Y) end
		day.Title.Text, day.Reward.Text = `Day {i}`, rewardText(reward)
		day.Icon.Image = if reward.Stars then templates:GetAttribute("Stars") else templates:GetAttribute("Case")
		day.Activated:Connect(function() press(i, day) end)
		day.Parent = board
		card.days[i] = day
	end
	table.insert(cards, card)
	return card
end

function PunchCardController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("PunchCard")
	local board = gui:WaitForChild("Canvas"):WaitForChild("Board")
	gui:WaitForChild("Templates"):WaitForChild("Last")
	own = PunchCardController.attach(board, gui.Templates, board.Info.Label)
	local close
	open, close = lobbyScreen(gui, own.days[1], PunchCardController.draw)
	buttonFx(board.Close, close)
end

return PunchCardController
