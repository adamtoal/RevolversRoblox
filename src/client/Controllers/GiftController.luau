--!strict
-- Gifts. StarterGui.Gift: the board over the shop (who is it for; then a note, and Roblox's purchase window) and the box that flies off.
-- StarterGui.GiftOpen: the box that lands in front of whoever got something, in the saloon. Both are hand-built, in pixels of a screen
-- 1920 x 879; a UIScale fits them. The server (GiftService) decides who can be given what, and everything about the purchase.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gifts = require(Shared:WaitForChild("Config"):WaitForChild("Gifts") :: ModuleScript) :: any
local Owned = require(Shared:WaitForChild("Owned") :: ModuleScript)
local Products = require(Shared:WaitForChild("Products") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Ui = (script.Parent :: any).Parent:WaitForChild("Ui")
local buttonFx = require(Ui:WaitForChild("ButtonFx") :: ModuleScript) :: any
local GiftCard = require(Ui:WaitForChild("GiftCard") :: ModuleScript) :: any
local inLobby = require(Ui:WaitForChild("InLobby") :: ModuleScript) :: any
local Juice = require(Ui:WaitForChild("Juice") :: ModuleScript) :: any
local lobbyScreen = require(Ui:WaitForChild("LobbyScreen") :: ModuleScript) :: any
local RobuxPrice = require(Ui:WaitForChild("RobuxPrice") :: ModuleScript) :: any
local robuxWindow = require(Ui:WaitForChild("RobuxWindow") :: ModuleScript) :: any
local UiSounds = require(Ui:WaitForChild("UiSounds") :: ModuleScript) :: any
local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript)

local WIDE, HIGH, BOARD = 1920, 879, Vector2.new(1240, 640)
local PHONE_HEIGHT, PHONE_WIDE, PHONE_HIGH = 560, 0.84, 0.94 -- on a screen this low the board fills so much of it
local ROW, STEP, CAP = 80, 88, 36 -- heights in the list: a person, from one to the next, a heading
local CARD_MIDDLE, CARD_TALL = Vector2.new(201, 353), 510 -- where the card stands on the board, and how high it may be
local SEARCH_WAIT, NAME_FROM = 0.5, 3 -- seconds after the last letter; letters
local ANSWER_WAIT = 12 -- seconds
local GREEN, SAND = Color3.fromHex("8df06a"), Color3.fromHex("cda985")
local SWITCH = TweenInfo.new(0.12)
local PROBLEMS: { [string]: string } = {
	Has = "Already has it", Yourself = "That's you", Restricted = "Not in your country", TheirCountry = "Not in their country", Nobody = "Not found",
	NotLoaded = "Your data isn't loaded", Waiting = "Your last gift is still on its way", Failed = "Try again in a moment",
}

type Person = { id: number, name: string, user: string, player: Player? }

local GiftController = {}

local me = Players.LocalPlayer
local gui: any, board: any, openGui: any
local input: InputContext
local remote: RemoteEvent
local itemId: string? = nil -- the board is open for this
local person: Person? = nil
local note, hidden = 1, false
local friends: { Person }? = nil
local found: { [string]: Person | "Nobody" } = {} -- by what was typed
local refused: { [string]: string } = {} -- what the server said, by item and user ID
local checking: number? = nil
local paying = false
local playing: RBXScriptConnection? = nil -- the box that flies off
local present: any = nil -- what the server says is waiting
local shown, openedOne, laterUntil = false, false, 0 -- shown: its box is on the screen
local openScreen: () -> boolean, closeScreen: () -> ()

local function clean(text: string): string
	return (text:gsub("[^%w_]", ""):lower())
end

---------------------------------------------------------------- moving

-- What a value is at t, from { time, value } points with a soft way between them.
local function at(t: number, points: { { number } }): number
	if t <= points[1][1] then return points[1][2] end
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if t < b[1] then
			local u = (t - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * u * u * (3 - 2 * u)
		end
	end
	return points[#points][2]
end

local function put(object: any, x: number, y: number, turn: number?, size: number?)
	object.Position, object.Rotation = UDim2.fromOffset(x, y), turn or 0
	if size then object.UIScale.Scale = math.max(size, 0.001) end
end

-- Draws every frame until it returns true.
local function run(draw: (t: number) -> boolean?): RBXScriptConnection
	local began, connection = os.clock(), nil :: RBXScriptConnection?
	connection = RunService.PreRender:Connect(function()
		if draw(os.clock() - began) and connection then connection:Disconnect() end
	end)
	draw(0)
	return connection :: RBXScriptConnection
end

local function fit()
	local size = gui.AbsoluteSize
	local k = math.min(size.X / WIDE, size.Y / HIGH)
	gui.Moment.UIScale.Scale, openGui.Stage.UIScale.Scale = k, k
	board.UIScale.Scale = if size.Y < PHONE_HEIGHT then math.min(size.X * PHONE_WIDE / BOARD.X, size.Y * PHONE_HIGH / BOARD.Y) else k
end

---------------------------------------------------------------- who is it for

local pick: (Person) -> ()

local function problemOf(who: Person): string?
	local id = itemId :: string
	local item = Products.items[id]
	if item.tab and who.player and Owned.get(who.player, item.tab, id) then return PROBLEMS.Has end
	return refused[id .. who.id]
end

local function face(picture: any, userId: number)
	picture.Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
end

local function drawList()
	if itemId == nil then return end
	local rows, typed = board.Pick.Plate.Rows, clean(board.Pick.Find.Box.Text)
	for _, old in rows:GetChildren() do if old:IsA("GuiObject") then old:Destroy() end end
	local y, shown, exact = 0, 0, false
	local function heading(text: string)
		local cap = gui.Templates.Cap:Clone()
		cap.Text, cap.Position, cap.Visible, cap.Parent = text, UDim2.fromOffset(4, y), true, rows
		y += CAP
	end
	local function section(title: string, people: { Person }, here: boolean)
		local first = true
		for _, who in people do
			if typed ~= "" and who.user:lower():sub(1, #typed) ~= typed and clean(who.name):sub(1, #typed) ~= typed then continue end
			exact = exact or who.user:lower() == typed
			if shown >= Gifts.Rows then continue end
			if first then heading(title) end
			first = false
			shown += 1
			local row, problem = gui.Templates.Row:Clone(), problemOf(who)
			row.Label.Text, row.User.Text = who.name, "@" .. who.user
			face(row.Face, who.id)
			row.State.Text = if checking == who.id then "One moment" else problem or (if here then "Here now" else "")
			row.State.TextColor3 = if here and problem == nil then GREEN else SAND
			row.Fade.Visible = problem ~= nil
			row.Position, row.Visible, row.Parent = UDim2.fromOffset(0, y), true, rows
			if problem == nil then row.Activated:Connect(function() pick(who) end) end
			y += STEP
		end
	end
	local here, seen = {}, {}
	for _, other in Players:GetPlayers() do
		if other == me then continue end
		seen[other.UserId] = true
		table.insert(here, { id = other.UserId, name = other.DisplayName, user = other.Name, player = other })
	end
	table.sort(here, function(a, b) return a.name:lower() < b.name:lower() end)
	section("In this server", here, true)
	local away = {}
	for _, friend in friends or {} do if not seen[friend.id] then table.insert(away, friend) end end
	section("Your friends", away, false)
	if not exact and #typed >= NAME_FROM then
		local who = found[typed]
		if who == nil then heading("Looking...") elseif who == "Nobody" then heading(`Nobody is called "{typed}"`) elseif not seen[who.id] then section("On Roblox", { who }, false) end
	elseif shown == 0 then
		heading(if #typed > 0 then `Type at least {NAME_FROM} letters` else "Type a username to find anyone on Roblox")
	end
	rows.CanvasSize = UDim2.fromOffset(0, y)
end

local searches = 0
local function search()
	drawList()
	local typed = clean(board.Pick.Find.Box.Text)
	searches += 1
	local mine = searches
	if #typed < NAME_FROM or found[typed] then return end
	task.wait(SEARCH_WAIT)
	if mine ~= searches or itemId == nil then return end
	local ok, id = pcall(Players.GetUserIdFromNameAsync, Players, typed)
	if ok then
		local good, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, { id })
		local info = good and infos[1]
		found[typed] = { id = id, name = if info then info.DisplayName else typed, user = if info then info.Username else typed }
	else
		found[typed] = "Nobody"
		task.delay(Gifts.Remember, function() found[typed] = nil end) -- it may have been Roblox that didn't answer
	end
	if mine == searches then drawList() end
end

local function loadFriends()
	if friends then return end
	local list: { Person } = {}
	friends = list
	local ok = pcall(function()
		local pages = Players:GetFriendsAsync(me.UserId)
		while true do
			for _, friend in pages:GetCurrentPage() :: { any } do
				if #list < Gifts.Friends then table.insert(list, { id = friend.Id, name = friend.DisplayName, user = friend.Username }) end
			end
			if pages.IsFinished or #list >= Gifts.Friends then break end
			pages:AdvanceToNextPageAsync()
		end
	end)
	table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
	if not ok and #list == 0 then friends = nil end
	if board.Pick.Visible then drawList() end
end

---------------------------------------------------------------- the two steps

local function choose(object: GuiObject) -- what a controller is on
	GuiService.SelectedObject = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then object else nil
end

local function drawPay()
	board.Done.Foot.Pay.Top.Label.Text = if paying then "One moment" else RobuxPrice.text(itemId :: string)
end

local function drawDone()
	local who, done = person :: Person, board.Done
	done.Who.Label.Text, done.Who.User.Text = who.name, "@" .. who.user
	face(done.Who.Face, who.id)
	done.Say.Pick.Label.Text = Gifts.Notes[note]
	done.Say.Notes.Visible = false
	done.Foot.Label.Text = if Players:GetPlayerByUserId(who.id) then "They get it right away" else "They get it next time they play"
	TweenService:Create(done.Say.Switch.Knob, SWITCH, { Position = UDim2.fromScale(if hidden then 0.756756783 else 0.243243217, 0.5) }):Play()
	done.Say.Switch.On.Visible = hidden
	drawPay()
end

local function step(done: boolean)
	board.Pick.Visible, board.Done.Visible = not done, done
	board.Title.Text = if done then "Almost there" else "Who is it for?"
	if done then
		drawDone()
		choose(board.Done.Foot.Pay)
	else
		checking = nil
		drawList()
		choose(board.Pick.Find.Box)
	end
end

pick = function(who: Person)
	if checking or itemId == nil then return end
	checking, person = who.id, who
	remote:FireServer("Check", itemId, who.id)
	drawList()
	task.delay(ANSWER_WAIT, function()
		if checking ~= who.id then return end
		checking = nil
		drawList()
	end)
end

local function onChecked(id: string, userId: number, problem: string?)
	if checking ~= userId or id ~= itemId then return end
	checking = nil
	if problem then
		refused[id .. userId] = PROBLEMS[problem] or PROBLEMS.Failed
		drawList()
		if problem == "Failed" then
			task.wait(2)
			refused[id .. userId] = nil
			drawList()
		end
	else
		step(true)
	end
end

local function setPaying(on: boolean)
	paying = on
	if itemId then drawPay() end
end

local function pay()
	if paying or itemId == nil or person == nil then return end
	setPaying(true)
	remote:FireServer("Send", itemId, person.id, note, hidden)
	local asked = os.clock()
	while paying and os.clock() - asked < ANSWER_WAIT do task.wait() end
	if not me:GetAttribute("RobuxWindow") then setPaying(false) end
end

local function refuse(problem: string) -- at the place where it says when they get it
	setPaying(false)
	if itemId == nil or not board.Done.Visible then return end
	local label = board.Done.Foot.Label
	label.Text = PROBLEMS[problem] or PROBLEMS.Failed
	UiSounds.play("TooFew")
	task.wait(3)
	if itemId and board.Done.Visible then drawDone() end
end

---------------------------------------------------------------- open and close

function GiftController.isOpen(): boolean return itemId ~= nil end

function GiftController.open(id: string)
	if itemId or playing or not inLobby() then return end
	itemId, person, note, hidden, paying, checking = id, nil, 1, false, false, nil
	table.clear(refused)
	fit()
	gui.Enabled, gui.Shade.Visible, board.Visible, gui.Moment.Visible, input.Enabled = true, true, true, false, true
	local shape = GiftCard.shape(id)
	local wide = math.min(330, CARD_TALL / shape)
	board.Card.Size = UDim2.fromOffset(wide, wide * shape)
	board.Card.Position = UDim2.fromOffset(CARD_MIDDLE.X, CARD_MIDDLE.Y)
	GiftCard.fill(board.Card, id)
	board.Pick.Find.Box.Text = ""
	board.Pick.Plate.Rows.CanvasPosition = Vector2.zero
	step(false)
	task.spawn(loadFriends)
end

local function closeBoard()
	if itemId == nil then return end
	itemId, checking = nil, nil
	input.Enabled, board.Visible = false, false
	board.Pick.Find.Box:ReleaseFocus()
	GiftCard.clear(board.Card)
	GuiService.SelectedObject = nil
end

function GiftController.close()
	closeBoard()
	if playing then playing:Disconnect() end
	playing = nil
	gui.Enabled = false
	GiftCard.clear(gui.Moment.Card)
end

-- The card drops into the box, the lid closes, and off it goes.
local function onSent(id: string, name: string, here: boolean)
	robuxWindow()
	setPaying(false)
	UiSounds.play("Buy")
	if not inLobby() or not (me :: any).PlayerGui.Shop.Menu.Visible then return end
	GiftController.close()
	local moment = gui.Moment
	local box, card = moment.Box, moment.Card
	fit()
	gui.Enabled, gui.Shade.Visible, moment.Visible, board.Visible = true, true, true, false
	local wide = 270
	card.Size = UDim2.fromOffset(wide, wide * GiftCard.shape(id))
	GiftCard.fill(card, id)
	moment.Title.Text, moment.Text.Text = `Sent to {name}!`, if here then "They get it right away" else "They get it next time they play"
	local calm, landed = GuiService.ReducedMotionEnabled, false
	playing = run(function(t: number): boolean?
		if t >= 3.05 then
			GiftController.close()
			return true
		end
		if calm then t = math.max(t, 1.5) end
		card.Visible = t < 0.75
		put(card, 960, 330 + at(t, { { 0, 0 }, { 0.41, 40 }, { 0.75, 250 } }), 0, at(t, { { 0, 1 }, { 0.41, 0.55 }, { 0.75, 0.12 } }))
		put(box.Lid, 220, 220 + at(t, { { 0.5, -420 }, { 0.92, 14 }, { 1.03, -5 }, { 1.15, 0 } }), at(t, { { 0.5, -16 }, { 0.92, 0 } }))
		box.Lid.ImageTransparency = at(t, { { 0.5, 1 }, { 0.68, 0 } })
		if t > 0.92 and not landed then
			landed = true
			Juice.dust(box.Floor)
		end
		local hop = at(t, { { 1.15, 0 }, { 1.27, 1 }, { 1.4, 0 } })
		local off = if calm then 0 else math.clamp((t - 2.3) / 0.55, 0, 1) ^ 2
		put(box, 960 + 900 * off, 550 - 700 * off - 14 * hop, 24 * off, (1 + 0.05 * hop) * (1 - 0.5 * off))
		box.Visible = off < 1
		local up = at(t, { { 1.2, 0 }, { 1.5, 1 } })
		put(moment.Title, 960, 716 + 24 * (1 - up), 0)
		put(moment.Text, 960, 768 + 24 * (1 - up), 0)
		moment.Title.Visible, moment.Text.Visible = up > 0, up > 0
		return nil
	end)
end

---------------------------------------------------------------- opening one

local stageRun: RBXScriptConnection? = nil
local function play(draw: (number) -> boolean?)
	if stageRun then stageRun:Disconnect() end
	stageRun = run(function(t: number): boolean?
		return not openGui.Enabled or draw(if GuiService.ReducedMotionEnabled then t + 10 else t)
	end)
end

local function commas(n: number): string
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- The box drops in, and wiggles until it is opened.
local function land()
	local stage, landed = openGui.Stage, false
	for _, name in { "Card", "Paper", "Equip", "Later", "Nice" } do stage[name].Visible = false end
	stage.Gift.Visible, stage.Hit.Visible = true, true
	stage.Title.Text = `A gift from {present.name or "somebody"}!`
	put(stage.Gift.Lid, 270, 270, 0)
	stage.Gift.Lid.ImageTransparency = 0
	play(function(t: number): boolean?
		local u = (t - 0.9) % 2
		local turn = if t < 0.9 or t > 10 and GuiService.ReducedMotionEnabled then 0 else at(u, { { 1.44, 0 }, { 1.52, -4 }, { 1.64, 4 }, { 1.76, -3 }, { 1.88, 2 }, { 2, 0 } })
		put(stage.Gift, 960, 620 - 760 * (1 - math.clamp(t / 0.36, 0, 1) ^ 2) - at(t, { { 0.36, 0 }, { 0.47, 26 }, { 0.6, 0 } }), turn)
		if t > 0.36 and not landed then
			landed = true
			UiSounds.play("TradeAsk")
			Juice.dust(stage.Gift.Floor)
		end
		local up, down = at(t, { { 0.5, 0 }, { 0.8, 1 } }), at(t, { { 0.8, 0 }, { 1.1, 1 } })
		stage.Title.Visible, stage.Open.Visible = up > 0, down > 0
		put(stage.Title, 960, 120 + 24 * (1 - up))
		put(stage.Open, 960, 781 + 24 * (1 - down))
		return nil
	end)
end

-- The lid flies off, and the card comes out of the box with the note.
local function open()
	if openedOne or present == nil then return end
	openedOne = true
	local stage, item = openGui.Stage, Products.items[present.item]
	local wide = if item.tab then 330 else 400
	local card, paper = stage.Card, stage.Paper
	card.Size = UDim2.fromOffset(wide, wide * GiftCard.shape(present.item))
	GiftCard.fill(card, present.item)
	local text = Gifts.Notes[present.note] or ""
	paper.Note.Text, paper.Note.TextSize = text, if #text > 16 then 34 else 42
	paper.From.Text = present.name or "Somebody"
	paper.Face.Visible = present.from ~= nil
	paper.From.Position = UDim2.fromOffset(if present.from then 186 else 120, paper.From.Position.Y.Offset)
	if present.from then face(paper.Face, present.from) end
	local twice = item.tab ~= nil and present.stars ~= nil -- they had it already
	local wear = item.tab ~= nil and not twice
	paper.Twice.Visible, paper.Twice.Text = twice, if twice then `You have this one already: {commas(present.stars)} Stars instead` else ""
	stage.Title.Visible, stage.Open.Visible, stage.Hit.Visible = false, false, false
	local middle = Vector2.new(950 - wide / 2, 430)
	local burst = false
	UiSounds.play("Reward")
	play(function(t: number): boolean?
		put(stage.Gift.Lid, 270 + at(t, { { 0.15, 0 }, { 0.6, 430 } }), 270 + at(t, { { 0, 0 }, { 0.15, -60 }, { 0.6, -720 } }), at(t, { { 0, 0 }, { 0.15, -5 }, { 0.6, 80 } }))
		stage.Gift.Lid.ImageTransparency = at(t, { { 0.48, 0 }, { 0.6, 1 } })
		if t > 0.2 and not burst then
			burst = true
			local spot = stage.Gift.AbsolutePosition + stage.Gift.AbsoluteSize * Vector2.new(0.5, 0.6)
			Juice.burstAt(spot.X, spot.Y, 14)
		end
		local aside = at(t, { { 0.68, 960 }, { 1.2, middle.X } })
		card.Visible = t > 0.25
		put(card, aside, middle.Y + at(t, { { 0.25, 110 }, { 0.68, -120 }, { 1.2, 0 } }), 0, at(t, { { 0.25, 0.2 }, { 0.68, 0.62 }, { 1.2, 1 } }))
		put(stage.Gift, 960, 620 + 760 * math.clamp((t - 0.8) / 0.45, 0, 1) ^ 2)
		local up, late = at(t, { { 0.95, 0 }, { 1.3, 1 } }), at(t, { { 1.15, 0 }, { 1.5, 1 } })
		paper.Visible = up > 0
		put(paper, 1245, 355 + 24 * (1 - up), 2)
		stage.Equip.Visible, stage.Later.Visible, stage.Nice.Visible = wear and late > 0, wear and late > 0, not wear and late > 0
		put(stage.Equip, 1160, 581 + 24 * (1 - late))
		put(stage.Later, 1383, 581 + 24 * (1 - late))
		put(stage.Nice, 1245, 581 + 24 * (1 - late))
		if t < 1.5 then return nil end
		choose(if wear then stage.Equip else stage.Nice)
		return true
	end)
end

-- Done with it: only now does the server give the Stars and send the next one.
local function finish(wear: boolean)
	local was = present
	if not openedOne or was == nil then return end
	closeScreen()
	if wear then Remotes.get("Equip"):FireServer(Products.items[was.item].tab, was.item) end
	present, shown, openedOne = nil, false, false
	remote:FireServer("Opened", was.id)
	GiftCard.clear(openGui.Stage.Card)
end

-- Shows what is waiting as soon as the player stands in the saloon with nothing open.
local function watch()
	local hud = (me :: any).PlayerGui:WaitForChild("Hud")
	local loading = (me :: any).PlayerGui:WaitForChild("LoadingScreen")
	while true do
		task.wait(0.5)
		if shown and not openGui.Enabled then -- closed with a controller's B, or by a match
			shown = false
			if openedOne then finish(false) elseif present then laterUntil = os.clock() + Gifts.Later end
		end
		if present == nil or Products.items[present.item] == nil or shown or os.clock() < laterUntil then continue end
		if loading.Enabled or not inLobby() or not hud.Enabled or not hud.Root.Visible or MenuController.isOpen() or me:GetAttribute("RobuxWindow") then continue end
		if openScreen() then
			fit()
			shown = true
			land()
		end
	end
end

----------------------------------------------------------------

local function buildInput()
	local K = Enum.KeyCode
	input = Instance.new("InputContext")
	input.Name, input.Priority, input.Sink, input.Enabled = "GiftMenu", 5060, true, false -- over the shop's
	local function action(name: string, keys: { Enum.KeyCode }): InputAction
		local new = Instance.new("InputAction")
		new.Name, new.Type = name, Enum.InputActionType.Bool
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode, binding.Parent = key, new
		end
		new.Parent = input
		return new
	end
	action("Block", { K.W, K.A, K.S, K.D, K.Up, K.Down, K.Space, K.LeftControl, K.LeftShift, K.Left, K.Right, K.Q, K.E, K.C, K.K, K.L, K.J, K.N, K.V, K.I, K.P, K.O, K.MouseLeftButton, K.ButtonR2, K.ButtonL2, K.ButtonL1, K.ButtonR1 })
	action("Close", { K.ButtonB }).Pressed:Connect(GiftController.close)
	input.Parent = ReplicatedStorage
end

function GiftController.start()
	local playerGui: any = me:WaitForChild("PlayerGui")
	gui, openGui, remote = playerGui:WaitForChild("Gift"), playerGui:WaitForChild("GiftOpen"), Remotes.get("Gift")
	board = gui:WaitForChild("Board")
	gui:WaitForChild("Templates"):WaitForChild("Row")
	openGui:WaitForChild("Stage"):WaitForChild("Nice")
	buildInput()
	openScreen, closeScreen = lobbyScreen(openGui, openGui.Stage.Open)

	gui.Shade.Activated:Connect(function() if itemId and not paying then GiftController.close() end end)
	buttonFx(board.Close, GiftController.close)
	board.Pick.Find.Box:GetPropertyChangedSignal("Text"):Connect(function() if itemId then search() end end)
	local done = board.Done
	buttonFx(done.Who.Change, function() if not paying then step(false) end end)
	buttonFx(done.Foot.Pay, pay)
	done.Say.Switch.Activated:Connect(function()
		hidden = not hidden
		drawDone()
	end)
	done.Say.Pick.Activated:Connect(function()
		done.Say.Notes.Visible = not done.Say.Notes.Visible
		if done.Say.Notes.Visible then choose(done.Say.Notes["Note" .. note]) end
	end)
	for i, text in Gifts.Notes do
		local line = gui.Templates.Note:Clone()
		line.Name, line.Text, line.Visible = "Note" .. i, text, true
		line.Position = UDim2.fromOffset(0, (i - 1) * line.Size.Y.Offset + 6)
		line.Activated:Connect(function()
			note = i
			drawDone()
			choose(done.Say.Pick)
		end)
		line.Parent = done.Say.Notes
	end
	RobuxPrice.changed:Connect(function() if itemId then drawPay() end end)

	local stage = openGui.Stage
	buttonFx(stage.Open, open)
	stage.Hit.Activated:Connect(open)
	buttonFx(stage.Equip, function() finish(true) end)
	buttonFx(stage.Later, function() finish(false) end)
	buttonFx(stage.Nice, function() finish(false) end)

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	for _, signal in { Players.PlayerAdded, Players.PlayerRemoving } do
		signal:Connect(function()
			task.wait()
			if itemId and board.Pick.Visible then drawList() end
		end)
	end
	remote.OnClientEvent:Connect(function(action: string, ...: any)
		if action == "Checked" then onChecked(...)
		elseif action == "No" then refuse((select(2, ...)))
		elseif action == "Cancelled" then setPaying(false)
		elseif action == "Sent" then onSent(...)
		elseif action == "Present" then present = ... end
	end)
	task.spawn(watch)
end

return GiftController
