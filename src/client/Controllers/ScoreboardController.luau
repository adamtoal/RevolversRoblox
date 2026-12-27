--!strict
-- The player list on the right and the timer and team scores at the top (UI: adamtoal).
-- Drives the hand-built StarterGui.Scoreboard; the look lives there.
-- During a round the list is split by team, in Free-for-All ranked by kills; otherwise everyone is in one list.
-- Levels show in the lobby only (player attribute Level, Config/Progress).
-- In Free-for-All the top shows your own kills and those of the best other one.
-- Reads State, Mode, EndsAt, CowboysScore and SheriffsScore on ReplicatedStorage.Round, and each player's Team.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Match = require(Config:WaitForChild("Match") :: ModuleScript) :: any
local Progress = require(Config:WaitForChild("Progress") :: ModuleScript) :: any
local Round = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Round") :: ModuleScript)
local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Standings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Standings") :: ModuleScript)
local inLobby = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("InLobby") :: ModuleScript) :: any
local buttonFx = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any

local PHONE_HEIGHT, PHONE_SCALE = 560, 1.2 -- small screens: everything a bit bigger, and the list starts folded
local PHONE_LIST_Y = 0.17 -- the list opens below its button there
-- The list's layout, in pixels of the 1600x900 design.
local WIDTH, HEIGHT = 232, 640 -- of the List frame everything is placed in
local EDGE, HEADER, ROW, ROW_GAP, PANEL_GAP = 15, 40, 29, 5, 13
local LEVEL_ROW, LEVEL_GAP = 34, 3 -- rows with a level badge
local NAME_WIDTH = 0.64 -- of a row, next to a badge

local ORDINALS = { "1st", "2nd" }

local ScoreboardController = {}

local round: any, gui: any, list: any
local made: { Instance } = {}
local phone, open = false, false

local function inRound(): boolean
	local state = round:GetAttribute("State")
	return (state == "Playing" or state == "Ended") and not inLobby()
end

-- Puts a frame at a design-pixel rect, keeping its corner and outline the size its attributes say.
local function place(frame: any, x: number, y: number, width: number, height: number)
	frame.Position = UDim2.fromScale(x / WIDTH, y / HEIGHT)
	frame.Size = UDim2.fromScale(width / WIDTH, height / HEIGHT)
	local side = math.min(width, height)
	frame.UICorner.CornerRadius = UDim.new(frame:GetAttribute("Radius") / side, 0)
	frame.UIStroke.Thickness = frame:GetAttribute("Outline") / side
end

local function alone(): boolean
	return inRound() and Round.mode() == "FreeForAll"
end

local function showLevel(row: any, player: Participants.Participant)
	local level, tier = player:GetAttribute("Level") or 1, 1
	for i, from in Progress.LevelTiers do if level >= from then tier = i end end
	row.Level.Image, row.Level.Label.Text, row.Level.Visible = gui.Templates:GetAttribute(`Level{tier}`) or "", tostring(level), true
	row.Label.Size = UDim2.fromScale(NAME_WIDTH, row.Label.Size.Y.Scale)
end

local function drawList()
	for _, item in made do item:Destroy() end
	table.clear(made)

	local groups: { [string]: { Participants.Participant } } = { Cowboys = {}, Sheriffs = {}, Players = {} }
	local split, ranked = inRound(), alone()
	for _, who in Participants.all() do
		local team = Participants.team(who)
		if ranked and team then continue end
		table.insert(split and team and groups[team] or groups.Players, who)
	end
	if ranked then groups.Alone = Standings.list() end

	local y, width = EDGE, WIDTH - 2 * EDGE
	local ROW, ROW_GAP = if split then ROW else LEVEL_ROW, if split then ROW_GAP else LEVEL_GAP
	local function add(template: any): any
		local item = template:Clone()
		item.Visible = true
		table.insert(made, item)
		return item
	end
	for _, name in if ranked then { "Alone", "Players" } elseif split then { "Cowboys", "Sheriffs", "Players" } else { "Players" } do
		local members = groups[name]
		if name == "Players" and #members == 0 then continue end
		if name ~= "Alone" then table.sort(members, function(a, b) return Participants.displayName(a):lower() < Participants.displayName(b):lower() end) end
		local panel, header = add(gui.Templates.Panel), add(gui.Templates[name])
		local height = HEADER + ROW_GAP + 3 + #members * (ROW + ROW_GAP)
		place(panel, EDGE, y, width, height)
		place(header, EDGE, y, width, HEADER)
		panel.Parent, header.Parent = list, list
		for i, player in members do
			local row = add(gui.Templates[(if player == Players.LocalPlayer then "Own" else "") .. (if name == "Alone" then "PlaceRow" else "Row")])
			if name == "Alone" then row.Place.Text, row.Kills.Text = tostring(Standings.place(player)), tostring(Standings.kills(player)) end
			row.Label.Text = Participants.displayName(player)
			if not split then showLevel(row, player) end
			place(row, EDGE + 7, y + HEADER + ROW_GAP + 2 + (i - 1) * (ROW + ROW_GAP), width - 14, ROW)
			row.Parent = list
		end
		y += height + PANEL_GAP
	end
	place(list.Back, 0, 0, WIDTH, y - PANEL_GAP + EDGE)
end

local function drawScore()
	gui.Score.Visible = inRound()
	gui.Score.Clock.Goal.Text = `First to {Match.ScoreCap[Round.mode()]}`
	local ranked = alone()
	gui.Score.Cowboys.Visible, gui.Score.Sheriffs.Visible = not ranked, not ranked
	gui.Score.You.Visible, gui.Score.Rival.Visible = ranked, ranked
	if ranked then
		local list = Standings.list()
		local rival = if list[1] == Players.LocalPlayer then list[2] else list[1]
		gui.Score.You.Label.Text = tostring(Standings.kills(Players.LocalPlayer))
		gui.Score.Rival.Who.Text = if rival then ORDINALS[Standings.place(rival)] or "" else ""
		gui.Score.Rival.Label.Text = if rival then tostring(Standings.kills(rival)) else ""
	end
	gui.Score.Cowboys.Label.Text = tostring(round:GetAttribute("CowboysScore") or 0)
	gui.Score.Sheriffs.Label.Text = tostring(round:GetAttribute("SheriffsScore") or 0)
	-- Once the round has ended EndsAt counts the intermission, so the clock stays where it stopped.
	if round:GetAttribute("State") == "Playing" then
		local left = math.max(math.ceil((round:GetAttribute("EndsAt") or 0) - Workspace:GetServerTimeNow()), 0)
		gui.Score.Clock.Time.Text = string.format("%d:%02d", left // 60, left % 60)
	end
end

local function fit()
	phone = gui.Root.AbsoluteSize.Y < PHONE_HEIGHT
	local scale = if phone then PHONE_SCALE else 1
	local listSize, scoreSize = list:GetAttribute("DesignSize"), gui.Score:GetAttribute("DesignSize")
	list.Size = UDim2.fromScale(listSize.X * scale, listSize.Y * scale)
	gui.Score.Size = UDim2.fromScale(scoreSize.X * scale, scoreSize.Y * scale)
	list.Position = UDim2.fromScale(list.Position.X.Scale, if phone then PHONE_LIST_Y else list:GetAttribute("DesignY"))
	gui.PlayersButton.Visible = phone
	list.Visible = open or not phone
end

function ScoreboardController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("Scoreboard")
	list = gui:WaitForChild("List")
	round = ReplicatedStorage:WaitForChild("Round")
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) -- ours replaces Roblox's

	buttonFx(gui.PlayersButton, function()
		open = not open
		fit()
	end)
	gui.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- The Loadout menu fills the screen.
	local menu = playerGui:WaitForChild("Loadout"):WaitForChild("Menu") :: any
	local function cover() gui.Enabled = not menu.Visible end
	menu:GetPropertyChangedSignal("Visible"):Connect(cover)
	cover()

	Participants.onAdded(function(who)
		Participants.teamChanged(who):Connect(drawList)
		who:GetAttributeChangedSignal("Level"):Connect(drawList)
		for _, stat in { "RoundKills", "RoundDeaths" } do
			who:GetAttributeChangedSignal(stat):Connect(function() if alone() then drawList() end end)
		end
		drawList()
	end)
	Players.ChildRemoved:Connect(drawList) -- PlayerRemoving is too early: they are still listed then
	Participants.folder.ChildRemoved:Connect(drawList)
	local split = inRound()

	while true do
		if inRound() ~= split then
			split = not split
			drawList()
		end
		drawScore()
		task.wait(0.1)
	end
end

return ScoreboardController
