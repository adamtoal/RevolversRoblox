--!strict
-- Your party (UI: adamtoal): the spots above the lobby's menu buttons, the party window they open, and the invite that pops up.
-- Drives the hand-built StarterGui.Party, StarterGui.PartyAsk and Hud.Root.PlayRow.Spot1-4. Who is in which party is on the players
-- (attributes Party and PartySpot, PartyService); this only shows it and sends what the player wants.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Party") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Ui = (script.Parent :: any).Parent:WaitForChild("Ui")
local buttonFx = require(Ui:WaitForChild("ButtonFx") :: ModuleScript) :: any
local inLobby = require(Ui:WaitForChild("InLobby") :: ModuleScript) :: any
local lobbyScreen = require(Ui:WaitForChild("LobbyScreen") :: ModuleScript) :: any
local PartyNews = require(Ui:WaitForChild("PartyNews") :: ModuleScript) :: any
local portrait = require(Ui:WaitForChild("Portrait") :: ModuleScript) :: any
local UiSounds = require(Ui:WaitForChild("UiSounds") :: ModuleScript) :: any

local ROW, STEP, SHOWN = 96, 104, 488 -- heights in the list as it was drawn: a row, from one to the next, the part you see
local ROW_WIDTH = 0.965 -- the rest is for the scroll bar
local UNDER_TRADE = 0.31 -- of the screen: where the invite goes while a trade request is up
local AGAIN = 2 -- seconds until a head that went wrong is drawn again
local REFRESH = 0.2

local PartyController = {}
PartyController.spots = {} :: { any } -- the four in the lobby, for HudController

local me = Players.LocalPlayer
local gui: any, board: any, ask: any
local remote: RemoteEvent
local open: () -> boolean, close: () -> ()
local askHome: UDim2 -- where the invite is built
local asker: Player? = nil
local askUntil, askTime = 0, 1
local rows: { [Participants.Participant]: any } = {}
local asked: { [Participants.Participant]: boolean } = {} -- invited, no answer yet
local friends: { [Player]: boolean } = {}
local mates: { [string]: Player } = {} -- everyone who was in the party, by id: for a last picture of who left the server
local drawn: { [Instance]: string } = {} -- what each portrait shows

-- The player's party, the host first; alone: only them.
local function members(): { Player }
	local id, list = me:GetAttribute("Party"), {}
	if id == nil then return { me } end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Party") == id then table.insert(list, player) end
	end
	table.sort(list, function(a, b) return ((a:GetAttribute("PartySpot") or 9) :: number) < ((b:GetAttribute("PartySpot") or 9) :: number) end)
	return list
end

-- Draws someone only when it is another one than the last time, or in other clothes.
local function head(view: any, who: Participants.Participant?)
	local body = who and Participants.character(who)
	local look = if who then `{Participants.id(who)} {who:GetAttribute("EquippedCharacters")} {body and body:GetAttribute("Side")}` else ""
	if drawn[view] == look or who and view.AbsoluteSize.X < 1 then return end
	drawn[view] = look
	if who == nil then
		view.Picture:ClearAllChildren()
		return
	end
	-- One that goes wrong must not stop refresh(): then nobody's head would come any more until the next join. It is tried again instead.
	local ok, problem = pcall(portrait, view, who, true)
	if not ok then
		print(`[Portrait] {problem}`)
		task.delay(AGAIN, function() drawn[view] = nil end)
	end
end

local function levelOf(who: Participants.Participant): string
	return `Level {who:GetAttribute("Level") or 1}`
end

function PartyController.open()
	if open() then board.List.Rows.CanvasPosition = Vector2.zero end
end

function PartyController.invite(who: Participants.Participant)
	asked[who] = true
	remote:FireServer("Invite", who)
end

local function inviteFromRoblox()
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, me)
	if ok and can then SocialService:PromptGameInvite(me) else PartyNews.show("No", "You", "can't invite friends right now", me) end
end

---------------------------------------------------------------- drawing

local function drawSpots(party: { Player }, host: boolean)
	for i, spot in PartyController.spots do
		local who = party[i]
		spot.Empty.Visible, spot.Plus.Visible, spot.Person.Visible = who == nil, who == nil, who ~= nil
		spot.Visible = who ~= nil or host and i == #party + 1 -- one free spot, for who can invite
		if i == 1 then spot.Crown.Visible = #party > 1 end
		if who then mates[Participants.id(who)] = who end
		head(spot.Person.View, who)
	end
end

local function drawParty(party: { Player }, host: boolean)
	board.Count.Text = `{#party} / {Config.Size}`
	for i = 1, Config.Size do
		local spot, who = board["Spot" .. i], party[i]
		local person = spot.Person
		person.Visible, spot.Free.Visible = who ~= nil, who == nil
		spot.Free.Plus.Visible, spot.Free.Add.Visible = host, host
		head(person.Portrait.View, who)
		if who then
			person.Label.Text = who.DisplayName
			person.Text.Text = if i == 1 and #party > 1 then "Host" else levelOf(who)
		end
		if i == 1 then person.Crown.Visible = #party > 1 else person.Kick.Visible = host end
	end
	board.Leave.Visible, board.Alone.Visible = #party > 1, #party == 1
	board.Roblox.Invite.Visible = host
	board.Roblox.Label.Text = if host then "Friends on Roblox" else "Your host"
	board.Roblox.Text.Text = if host then "Send an invite to friends who aren't playing yet." else `{party[1].DisplayName} is the host.`
	board.Roblox.Text2.Text = if host then "They land in your party when they join." else "Only the host can invite and kick."
end

-- Everyone else in the server: friends first, then by name.
local function drawList(party: { Player }, host: boolean)
	local list = {}
	for _, who in Participants.all() do
		if not table.find(party, who) then table.insert(list, who) end
	end
	table.sort(list, function(a, b)
		if friends[a] ~= friends[b] then return friends[a] == true end
		return Participants.displayName(a):lower() < Participants.displayName(b):lower()
	end)
	for who, row in rows do
		if table.find(list, who) then continue end
		drawn[row.Portrait.View] = nil
		row:Destroy()
		rows[who] = nil
	end
	local scroll = board.List.Rows
	local long = math.max(#list * STEP, SHOWN)
	scroll.CanvasSize = UDim2.fromScale(0, long / SHOWN)
	for i, who in list do
		local row = rows[who]
		if row == nil then
			row = gui.Templates.Row:Clone()
			row.Visible, row.Parent = true, scroll
			rows[who] = row
			buttonFx(row.Invite, function() PartyController.invite(who) end)
		end
		row.Position, row.Size = UDim2.fromScale(0, (i - 1) * STEP / long), UDim2.fromScale(ROW_WIDTH, ROW / long)
		row.Label.Text = Participants.displayName(who)
		local body = Participants.character(who)
		local away = body == nil or body:GetAttribute("Armed") ~= false
		row.Text.Text = levelOf(who) .. (if friends[who] then " · Friend" else "") .. (if away then " · In a match" else "")
		row.Asked.Visible = host and asked[who] == true
		row.Invite.Visible = host and not away and not asked[who] and #party < Config.Size
		head(row.Portrait.View, who)
	end
	board.List.None.Visible = #list == 0
end

local function refresh()
	local party = members()
	local host = party[1] == me
	drawSpots(party, host)
	if not gui.Enabled then return end
	drawParty(party, host)
	drawList(party, host)
	local at = GuiService.SelectedObject -- a controller never stays on a button that has just gone
	if at and at:IsDescendantOf(board) and not (at :: any).Visible then GuiService.SelectedObject = board.Close end
end

-- HudController calls this once its screen is there.
function PartyController.buildSpots(row: any)
	for i = 1, Config.Size do
		local spot = row:WaitForChild("Spot" .. i)
		spot.Activated:Connect(PartyController.open)
		table.insert(PartyController.spots, spot)
	end
end

-- For PartyNews: the spot of someone in the party, for anyone else the free one, and whether the spots can be seen now.
local function spotOf(who: Instance?): (GuiObject?, boolean)
	local hud = (me :: any).PlayerGui.Hud
	local at = table.find(members(), who :: any) or #members() + 1
	local spot = PartyController.spots[at]
	return if spot and spot.Visible then spot else nil, hud.Enabled and hud.Root.Visible and hud.Root.PlayRow.Visible
end

---------------------------------------------------------------- the invite

local function answer(yes: boolean)
	if asker == nil then return end
	asker = nil
	ask.Visible = false
	remote:FireServer("Answer", yes)
end

local function onAsked(from: Player, seconds: number)
	asker, askTime, askUntil = from, seconds, os.clock() + seconds
	ask.Label.Text = from.DisplayName
	portrait(ask.Portrait.View, from, true)
	ask.Visible = true
	UiSounds.play("TradeAsk")
end

local function step()
	if asker == nil then return end
	ask.Time.Left.Size = UDim2.fromScale(math.clamp((askUntil - os.clock()) / askTime, 0, 1), 1)
	local trade = (me :: any).PlayerGui.TradeAsk.Canvas.Board
	ask.Position = if trade.Visible then UDim2.fromScale(askHome.X.Scale, UNDER_TRADE) else askHome
	if not inLobby() then answer(false) end -- the match has started
end

function PartyController.start()
	local playerGui = me:WaitForChild("PlayerGui")
	gui, ask = playerGui:WaitForChild("Party"), playerGui:WaitForChild("PartyAsk"):WaitForChild("Canvas"):WaitForChild("Board")
	board = gui:WaitForChild("Canvas"):WaitForChild("Board")
	gui:WaitForChild("Templates"):WaitForChild("Row")
	playerGui:WaitForChild("TradeAsk"):WaitForChild("Canvas"):WaitForChild("Board")
	askHome = ask.Position
	PartyNews.start(spotOf)
	remote = Remotes.get("Party")
	open, close = lobbyScreen(gui, board.Close)

	buttonFx(board.Close, function() close() end)
	buttonFx(board.Leave, function() remote:FireServer("Leave") end)
	buttonFx(board.Roblox.Invite, inviteFromRoblox)
	for i = 2, Config.Size do
		board["Spot" .. i].Free.Add.Activated:Connect(inviteFromRoblox)
		buttonFx(board["Spot" .. i].Person.Kick, function()
			local who = members()[i]
			if who then remote:FireServer("Kick", who) end
		end)
	end
	buttonFx(ask.Accept, function() answer(true) end)
	buttonFx(ask.Decline, function() answer(false) end)

	remote.OnClientEvent:Connect(function(action: string, ...: any)
		if action == "Asked" then
			onAsked(...)
		elseif action == "AskOver" then
			asker = nil
			ask.Visible = false
		elseif action == "Answered" then
			local who = ...
			if who then asked[who] = nil end
		elseif action == "News" then
			local kind, name, words, who, id = ...
			refresh() -- so a bubble finds the right spot
			PartyNews.show(kind, name, words, who or mates[id])
		end
	end)
	local function check(player: Player)
		local ok, yes = pcall(me.IsFriendsWithAsync, me, player.UserId)
		if ok and yes and player.Parent then friends[player] = true end
	end
	Players.PlayerAdded:Connect(check)
	Participants.onRemoved(function(who) asked[who], friends[who] = nil, nil end)
	for _, player in Players:GetPlayers() do
		if player ~= me then task.spawn(check, player) end
	end
	RunService.Heartbeat:Connect(step)
	while true do
		refresh()
		task.wait(REFRESH)
	end
end

return PartyController
