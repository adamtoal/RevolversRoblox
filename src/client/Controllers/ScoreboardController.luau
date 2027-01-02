--!strict
-- The player list on the right in the saloon, and the timer and team scores at the top in a match (UI: adamtoal).
-- Drives the hand-built StarterGui.Scoreboard; the look lives there.
-- In a match the list makes way for the board on Tab (MatchBoardController). Levels: player attribute Level, Config/Progress.
-- In Free-for-All the top shows your own kills and those of the best other one, in Bounty the bounties: first place green, the rest red.
-- Reads State, Mode, EndsAt, CowboysScore and SheriffsScore on ReplicatedStorage.Round.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Match = require(Config:WaitForChild("Match") :: ModuleScript) :: any
local Progress = require(Config:WaitForChild("Progress") :: ModuleScript) :: any
local Round = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Round") :: ModuleScript)
local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Standings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Standings") :: ModuleScript)
local Bounty = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bounty") :: ModuleScript)
local Bounties = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Bounty") :: ModuleScript)
local Cash = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Cash") :: ModuleScript) :: any
local MatchBoardController = require(script.Parent:WaitForChild("MatchBoardController") :: ModuleScript) :: any
local PlayerSettings = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any
local buttonFx = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any

local PHONE_HEIGHT, PHONE_SCALE = 560, 1.2 -- small screens: everything a bit bigger, and the list starts folded
local SETTINGS_WIDTH = 62 -- pixels: the Settings button in the top bar, with room around it
local PHONE_LIST_Y = 0.17 -- the list opens below its button there, and the top three of the Bounty mode stand there
-- The list's layout, in pixels of the 1600x900 design.
local WIDTH, HEIGHT = 232, 640 -- of the List frame everything is placed in
local EDGE, HEADER, ROW, ROW_GAP = 15, 40, 34, 3
local NAME_WIDTH = 0.64 -- of a row, next to a badge

local ORDINALS = { "1st", "2nd" }

local LATE, BEAT = Color3.fromHex("ffd64f"), 1.12

local ScoreboardController = {}

local round: any, gui: any, list: any
local made: { Instance } = {}
local phone, open = false, false

local inRound = MatchBoardController.inMatch

-- Puts a frame at a design-pixel rect, keeping its corner and outline the size its attributes say.
local function place(frame: any, x: number, y: number, width: number, height: number)
	frame.Position = UDim2.fromScale(x / WIDTH, y / HEIGHT)
	frame.Size = UDim2.fromScale(width / WIDTH, height / HEIGHT)
	local side = math.min(width, height)
	frame.UICorner.CornerRadius = UDim.new(frame:GetAttribute("Radius") / side, 0)
	frame.UIStroke.Thickness = frame:GetAttribute("Outline") / side
end

local function alone(): boolean
	return inRound() and Round.alone()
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

	local members = table.clone(Participants.all())
	table.sort(members, function(a, b) return Participants.displayName(a):lower() < Participants.displayName(b):lower() end)
	local width, height = WIDTH - 2 * EDGE, HEADER + ROW_GAP + 3 + #members * (ROW + ROW_GAP)
	local function add(template: any, x: number, y: number, w: number, h: number): any
		local item = template:Clone()
		item.Visible = true
		table.insert(made, item)
		place(item, x, y, w, h)
		item.Parent = list
		return item
	end
	add(gui.Templates.Panel, EDGE, EDGE, width, height)
	add(gui.Templates.Players, EDGE, EDGE, width, HEADER)
	for i, player in members do
		local row = add(gui.Templates[if player == Players.LocalPlayer then "OwnRow" else "Row"], EDGE + 7, EDGE + HEADER + ROW_GAP + 2 + (i - 1) * (ROW + ROW_GAP), width - 14, ROW)
		row.Label.Text = Participants.displayName(player)
		showLevel(row, player)
	end
	place(list.Back, 0, 0, WIDTH, height + 2 * EDGE)
end

local function drawScore()
	gui.Score.Visible = inRound()
	gui.Score.Clock.Goal.Text = Standings.goal()
	local ranked = alone()
	gui.Score.Cowboys.Visible, gui.Score.Sheriffs.Visible = not ranked, not ranked
	local bounties = Round.mode() == "Bounty"
	gui.Score.You.Visible, gui.Score.Rival.Visible = ranked and not bounties, ranked and not bounties
	gui.Score.YouBounty.Visible, gui.Score.RivalBounty.Visible = bounties, bounties
	if ranked then
		local list = Standings.list()
		local rival = if list[1] == Players.LocalPlayer then list[2] else list[1]
		local place = if rival then ORDINALS[Standings.place(rival)] or "" else ""
		if bounties then
			local you, other, leads = gui.Score.YouBounty, gui.Score.RivalBounty, Standings.leader() == Players.LocalPlayer
			you.Poster.Visible, you.Who.Visible = leads, not leads
			Cash.count(you.Money, Bounty.of(Players.LocalPlayer), if Standings.place(Players.LocalPlayer) == 1 then "Cash" else "Loss")
			other.Who.Text, other.Money.Visible = place, rival ~= nil
			if rival then Cash.count(other.Money, Bounty.of(rival), if Standings.place(rival) == 1 then "Cash" else "Loss") end
		else
			gui.Score.You.Label.Text = tostring(Standings.kills(Players.LocalPlayer))
			gui.Score.Rival.Who.Text = place
			gui.Score.Rival.Label.Text = if rival then tostring(Standings.kills(rival)) else ""
		end
	end
	gui.Score.Cowboys.Label.Text = tostring(round:GetAttribute("CowboysScore") or 0)
	gui.Score.Sheriffs.Label.Text = tostring(round:GetAttribute("SheriffsScore") or 0)
	-- Once the round has ended EndsAt counts the intermission, so the clock stays where it stopped.
	if round:GetAttribute("State") == "Playing" then
		local left = math.clamp(math.ceil((round:GetAttribute("EndsAt") or 0) - Workspace:GetServerTimeNow()), 0, Match.RoundDuration[Round.mode()]) -- it stands still during the countdown on the map
		local clock = gui.Score.Clock.Time
		local text = string.format("%d:%02d", left // 60, left % 60)
		-- The end of a Bounty match, where the lead can still change hands: gold, and it beats every second.
		local late = bounties and left <= Bounties.LastCall
		clock.TextColor3 = if late then LATE else Color3.new(1, 1, 1)
		if late and text ~= clock.Text then
			clock.UIScale.Scale = BEAT
			TweenService:Create(clock.UIScale, TweenInfo.new(0.5), { Scale = 1 }):Play()
		end
		clock.Text = text
	end
end

local function fit()
	phone = gui.Root.AbsoluteSize.Y < PHONE_HEIGHT
	local scale = if phone then PHONE_SCALE else 1
	local hud = scale * PlayerSettings.get("HudSize") -- what you see while playing
	local listSize, scoreSize = list:GetAttribute("DesignSize"), gui.Score:GetAttribute("DesignSize")
	list.Size = UDim2.fromScale(listSize.X * scale, listSize.Y * scale)
	gui.Score.Size = UDim2.fromScale(scoreSize.X * hud, scoreSize.Y * hud)
	-- On a narrow phone it moves right just enough for Settings, which sits next to Roblox's own buttons.
	local left = (gui.Root.AbsoluteSize.X - gui.Score.AbsoluteSize.X) / 2 + gui.Root.AbsolutePosition.X
	if Round.mode() == "Bounty" then left += gui.Score.YouBounty.Position.X.Scale * gui.Score.AbsoluteSize.X end -- wider than the rest
	local shift = if phone then math.max(GuiService.TopbarInset.Min.X + SETTINGS_WIDTH - left, 0) else 0
	gui.Score.Position = UDim2.new(gui.Score.Position.X.Scale, shift, gui.Score.Position.Y.Scale, gui.Score.Position.Y.Offset)
	list.Position = UDim2.fromScale(list.Position.X.Scale, if phone then PHONE_LIST_Y else list:GetAttribute("DesignY"))
	local wanted = gui.Wanted -- WantedController fills it
	local wantedSize, wantedPlace = wanted:GetAttribute("DesignSize"), wanted:GetAttribute("DesignPosition")
	wanted.Size = UDim2.fromScale(wantedSize.X * hud, wantedSize.Y * hud)
	wanted.Position = UDim2.fromScale(wantedPlace.X, if phone then PHONE_LIST_Y else wantedPlace.Y)
	-- In a match also on tablets, which have no Tab; there it sits left of Leave Match.
	gui.PlayersButton.Visible = phone or (inRound() and UserInputService.PreferredInput == Enum.PreferredInput.Touch)
	local place = if not inRound() then "DesignPosition" elseif phone then "MatchPosition" else "TabletPosition"
	gui.PlayersButton.Position = gui.PlayersButton:GetAttribute(place) or gui.PlayersButton.Position
	list.Visible = (open or not phone) and not inRound()
end

function ScoreboardController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("Scoreboard")
	list = gui:WaitForChild("List")
	round = ReplicatedStorage:WaitForChild("Round")
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) -- ours replaces Roblox's
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) -- one shot kills: it only showed up empty, and pushed Leave Match aside

	buttonFx(gui.PlayersButton, function()
		if inRound() then return MatchBoardController.switch() end
		open = not open
		fit()
	end)
	gui.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fit)
	PlayerSettings.follow("HudSize", fit)

	-- The Loadout menu fills the screen.
	local menu = playerGui:WaitForChild("Loadout"):WaitForChild("Menu") :: any
	local function cover() gui.Enabled = not menu.Visible end
	menu:GetPropertyChangedSignal("Visible"):Connect(cover)
	cover()

	Participants.onAdded(function(who)
		who:GetAttributeChangedSignal("Level"):Connect(drawList)
		drawList()
	end)
	Players.ChildRemoved:Connect(drawList) -- PlayerRemoving is too early: they are still listed then
	Participants.folder.ChildRemoved:Connect(drawList)
	local split = inRound()

	while true do
		if inRound() ~= split then
			split = not split
			fit()
		end
		drawScore()
		task.wait(0.1)
	end
end

return ScoreboardController
