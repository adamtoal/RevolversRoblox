--!strict
-- The scoreboard in a match (UI: adamtoal): on screen while Tab is held (L1 on a controller; on phones the Players button
-- switches it). Both teams, or in Free-for-All one list by place, then the map, the mode and your own numbers.
-- Drives the hand-built StarterGui.MatchBoard (`Board` for teams, `AloneBoard` for Free-for-All, `BountyBoard` for Bounty); the look lives there. The saloon has its own list (ScoreboardController).
-- Reads RoundKills, RoundDeaths, Streak and RoundStreak on each participant, Map and Mode on ReplicatedStorage.Round.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Standings = require(Shared:WaitForChild("Standings") :: ModuleScript)
local Bounty = require(Shared:WaitForChild("Bounty") :: ModuleScript)
local Cash = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Cash") :: ModuleScript) :: any
local inLobby = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("InLobby") :: ModuleScript) :: any

local KEYS = { Enum.KeyCode.Tab, Enum.KeyCode.ButtonL1 }
local POP, FROM = TweenInfo.new(0.14, Enum.EasingStyle.Back), 0.94 -- how it opens: time, and the size it starts at
local TEAM_ROWS, ALONE_ROWS = 4, 8 -- that fit a list; with more they get lower
local ROW = 0.92 -- how much of its step a row fills
local ENDINGS = { "st", "nd", "rd" }

local MatchBoardController = {}

local player = Players.LocalPlayer
local gui: any, scoreboard: any
local board: any -- the one for this mode
local held, switched = false, false
local rows: { Instance } = {}

function MatchBoardController.inMatch(): boolean
	local state = Round.state()
	return (state == "Playing" or state == "Ended") and not inLobby()
end

local function number(who: Participants.Participant, name: string): number
	return (who:GetAttribute(name) or 0) :: number
end

local function ratio(who: Participants.Participant): string
	return string.format("%.1f", number(who, "RoundKills") / math.max(number(who, "RoundDeaths"), 1))
end

local function drawList(list: any, members: { Participants.Participant }, alone: boolean)
	local bounties, leader = board == gui.BountyBoard, Standings.leader()
	local step = 1 / math.max(#members, if alone then ALONE_ROWS else TEAM_ROWS)
	for i, who in members do
		local row = gui.Templates[(if bounties then "Bounty" elseif alone then "Alone" else "") .. (if who == player then "OwnRow" else "Row")]:Clone()
		row.Position, row.Size = UDim2.fromScale(0, (i - 1) * step), UDim2.fromScale(1, ROW * step)
		if alone then row.Place.Text = tostring(Standings.place(who)) end
		row.Label.Text = Participants.displayName(who)
		row.Kills.Text, row.Deaths.Text = tostring(number(who, "RoundKills")), tostring(number(who, "RoundDeaths"))
		row.Ratio.Text = ratio(who)
		if bounties then
			Cash.write(row.Money, Bounty.of(who), "Cash")
			row.Poster.Visible, row.Place.Visible = who == leader, who ~= leader
		else
			row.Streak.Text = tostring(number(who, "Streak"))
		end
		row.Visible = true
		row.Parent = list.Rows
		table.insert(rows, row)
	end
end

local function draw()
	for _, row in rows do row:Destroy() end
	table.clear(rows)

	if board ~= gui.Board then
		drawList(board.List, Standings.list(), true)
	else
		local left, right = {}, {}
		for _, who in Standings.list() do table.insert(if Participants.team(who) == "Cowboys" then left else right, who) end
		drawList(board.Left, left, false)
		drawList(board.Right, right, false)
	end

	local folder = Round.folder()
	local map = folder and folder:GetAttribute("Map") or ""
	local cards = ReplicatedStorage.Assets:FindFirstChild("MapCards")
	local about = cards and cards:FindFirstChild(map)
	board.Map.Label.Text = about and about:GetAttribute("DisplayName") or map
	board.Map.Picture.Image = about and about:GetAttribute("Icon") or ""
	for _, tag in board.Map.Modes:GetChildren() do tag.Visible = tag.Name == Round.mode() end

	local stats, place = board.Stats, Standings.place(player)
	stats.Kills.Value.Text, stats.Deaths.Value.Text = tostring(number(player, "RoundKills")), tostring(number(player, "RoundDeaths"))
	if board == gui.BountyBoard then
		Cash.write(stats.Money.Value, Bounty.of(player), "Cash")
		Cash.write(stats.Best.Value, number(player, "BountyBest"), "Cash")
	else
		stats.Ratio.Value.Text, stats.Best.Value.Text = ratio(player), tostring(number(player, "RoundStreak"))
	end
	stats.Place.Value.Text = place .. (ENDINGS[place] or "th")
end

local function refresh()
	if board == nil then return end
	local wanted = if Round.mode() == "Bounty" then gui.BountyBoard elseif Round.alone() then gui.AloneBoard else gui.Board
	if wanted ~= board then
		board.Visible = false
		board = wanted
	end
	if not MatchBoardController.inMatch() then switched = false end
	-- Hidden whenever the timer at the top is: behind the menus and the winner screen.
	local show = (held or switched) and scoreboard.Enabled and MatchBoardController.inMatch()
	if show then draw() end
	if show == board.Visible then return end
	board.Visible = show
	if show then
		board.UIScale.Scale = FROM
		TweenService:Create(board.UIScale, POP, { Scale = 1 }):Play()
	end
end

-- The Players button on phones.
function MatchBoardController.switch()
	switched = not switched
	refresh()
end

function MatchBoardController.start()
	local playerGui = player:WaitForChild("PlayerGui")
	scoreboard = playerGui:WaitForChild("Scoreboard")
	gui = playerGui:WaitForChild("MatchBoard")
	gui:WaitForChild("AloneBoard")
	gui:WaitForChild("BountyBoard")
	board = gui:WaitForChild("Board")

	local context, action = Instance.new("InputContext"), Instance.new("InputAction")
	context.Name, action.Name, action.Type = "MatchBoardKeys", "Show", Enum.InputActionType.Bool
	for _, key in KEYS do
		local binding = Instance.new("InputBinding")
		binding.KeyCode, binding.Parent = key, action
	end
	action.Parent, context.Parent = context, ReplicatedStorage
	action.StateChanged:Connect(function(down: any)
		held = down == true
		refresh()
	end)
	scoreboard:GetPropertyChangedSignal("Enabled"):Connect(refresh)

	while true do -- live numbers while it is open
		task.wait(0.2)
		if board.Visible then refresh() end
	end
end

return MatchBoardController
