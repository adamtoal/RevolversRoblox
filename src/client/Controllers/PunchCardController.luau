--!strict
-- The daily punch card (UI: adamtoal): one punch each day for the next reward on the card. Drawn on the Challenges page (Ui/ChallengesPage).
-- A missed day loses nothing: the card waits. After the last day a new one starts. The server (CaseService) decides;
-- this shows the player attributes PunchDay and Punches (Config/Progress).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progress = require(Shared.Config:WaitForChild("Progress") :: ModuleScript) :: any
local Quests = require(Shared:WaitForChild("Quests") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local UiSounds = require(Client:WaitForChild("Ui"):WaitForChild("UiSounds") :: ModuleScript) :: any

local CARD = Progress.PunchCard
local ANSWER_WAIT = 5 -- seconds to wait for the server
local TELL_TIME = 4 -- seconds the reward stays in the bar below
local STAMP = TweenInfo.new(0.22, Enum.EasingStyle.Back)
local STAMP_FROM = 2.4 -- size the check comes down from
local BUMP = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
local BREATHE, BREATHE_SPEED = 0.05, 4 -- the reward of today grows and shrinks a little

local PunchCardController = {}

local player = Players.LocalPlayer
local days: { any } = {}
local info: any, idle: string -- idle: what info says while today's punch waits
local asking = false
local told, toldAt = "", -math.huge

function PunchCardController.ready(): boolean
	local last = player:GetAttribute("PunchDay")
	return last ~= nil and last < Quests.day(Workspace:GetServerTimeNow())
end

-- Until the next day (midnight CST): a new punch and new daily quests.
function PunchCardController.timeLeft(): string
	local rest = Quests.dayLeft(math.floor(Workspace:GetServerTimeNow()))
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
	for i, day in days do
		local now = ready and i == done + 1
		day.Now.Enabled, day.Other.Enabled = now, not now
		day.Ring.Visible, day.Check.Visible = now, i <= done
		day.Icon.UIScale.Scale = if now then 1 + breath else 1
	end
	info.Text = if os.clock() - toldAt < TELL_TIME then told
		elseif ready then idle
		else `Next punch in <font color="#ffd658">{PunchCardController.timeLeft()}</font>`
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
	UiSounds.play("Reward")
	if GuiService.ReducedMotionEnabled then return end
	day.Check.UIScale.Scale = STAMP_FROM
	TweenService:Create(day.Check.UIScale, STAMP, { Scale = 1 }):Play()
	TweenService:Create(day.UIScale, BUMP, { Scale = 0.95 }):Play()
end

-- Puts the seven days on a board; call it before draw.
function PunchCardController.attach(board: any, templates: any, newInfo: any, newIdle: string)
	info, idle = newInfo, newIdle
	local step = templates.Day:GetAttribute("Step") :: Vector2
	for i, reward in CARD do
		local day = (if i == #CARD then templates.Last else templates.Day):Clone()
		day.Name, day.Visible, day.LayoutOrder = `Day{i}`, true, i
		if i < #CARD then day.Position += UDim2.fromScale((i - 1) % 3 * step.X, (i - 1) // 3 * step.Y) end
		day.Title.Text, day.Reward.Text = `Day {i}`, rewardText(reward)
		day.Icon.Image = if reward.Stars then templates:GetAttribute("Stars") else templates:GetAttribute("Case")
		day.Activated:Connect(function() press(i, day) end)
		day.Parent = board
		days[i] = day
	end
end

return PunchCardController
