--!strict
-- The lobby HUD (UI: adamtoal): money, daily quests, Play and the menu buttons. Drives the hand-built StarterGui.Hud; the look lives there.
-- Hidden during a match. Settings and Shop are in the top bar (Packages/TopbarPlus, not our code), which the winner screen and the menus hide.
-- Reads the player attributes in Config/Progress (set by ProgressService and CaseService) and State, EndsAt on ReplicatedStorage.Round.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progress = require(Shared:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local Icon = require(Client:WaitForChild("Packages"):WaitForChild("TopbarPlus") :: ModuleScript) :: any
local Juice = require(Client:WaitForChild("Ui"):WaitForChild("Juice") :: ModuleScript) :: any
local StarsMoment = require(Client.Ui:WaitForChild("StarsMoment") :: ModuleScript) :: any
local UiSounds = require(Client.Ui:WaitForChild("UiSounds") :: ModuleScript) :: any
local keyBadge = require(Client.Ui:WaitForChild("KeyBadge") :: ModuleScript) :: any
local buttonFx = require(Client:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local source = require(Client.Ui:WaitForChild("Source") :: ModuleScript)
local inLobby = require(Client.Ui:WaitForChild("InLobby") :: ModuleScript) :: any
local CaseMenu = require(Client.Ui:WaitForChild("CaseMenu") :: ModuleScript) :: any
local CaseController = require(script.Parent:WaitForChild("CaseController") :: ModuleScript) :: any
local Quests = require(Shared:WaitForChild("Quests") :: ModuleScript)
local BountyController = require(script.Parent:WaitForChild("BountyController") :: ModuleScript) :: any
local LevelRewardsController = require(script.Parent:WaitForChild("LevelRewardsController") :: ModuleScript) :: any
local LoadoutController = require(script.Parent:WaitForChild("LoadoutController") :: ModuleScript) :: any
local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript) :: any
local PartyController = require(script.Parent:WaitForChild("PartyController") :: ModuleScript) :: any
local PunchCardController = require(script.Parent:WaitForChild("PunchCardController") :: ModuleScript) :: any
local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript) :: any
local TradeController = require(script.Parent:WaitForChild("TradeController") :: ModuleScript) :: any
local ShopController = require(script.Parent:WaitForChild("ShopController") :: ModuleScript) :: any

local PHONE_HEIGHT, PHONE_SCALE = 560, 1.35 -- small screens: everything a bit bigger, without the quests on the left
local SAY_TIME = 2 -- seconds a message stays
local TOPBAR_ORDER = 30 -- above every menu (Cases is 25)
local TOPBAR_MATCH = 41 -- in a match also above Settings
local KEYS = { Settings = Enum.KeyCode.P, Shop = Enum.KeyCode.K, Quests = Enum.KeyCode.I, ["Leave Match"] = Enum.KeyCode.L } -- shown on the top bar's buttons; Settings listens itself
local HOVER, PRESS = 1.1, 0.94 -- size of a menu button's picture
local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local HudController = {}

local player = Players.LocalPlayer
local gui: any, root: any, message: any, round: any
local rows: { any } = {} -- the daily quests
local topIcons: { [string]: any } = {}
local phone = false
local said = 0
local news: { string } = {} -- quests and levels finished, told one by one in the lobby
local level: number? = nil -- as last shown; nil until the player's data has loaded
local questDone: { [string]: boolean } = {} -- by day or week, and Id

local function commas(n: number): string
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function say(text: string)
	said += 1
	local mine, pill = said, message.Pill
	pill.Label.Text, pill.Visible = text, true
	task.delay(SAY_TIME, function()
		if mine == said then pill.Visible = false end
	end)
end

local function soon(what: string): () -> ()
	return function() say(`{what}: coming soon!`) end
end

local function openQuests()
	LevelRewardsController.open(nil, "Quests")
end

local function openShop(at: string?)
	if root.Visible then ShopController.setOpen(true, at) else say("The shop is open in the lobby") end
end

-- From the Loadout, for something the player doesn't own yet: opens the place that has it, at the item. Closing that goes back to the Loadout.
local function getLocked(tab: string, itemName: string, rarity: string)
	local from = source(tab, itemName)
	if from == nil then return end
	if not inLobby() then
		say("You can get this in the lobby")
		return
	end
	local function back() if inLobby() then LoadoutController.openMenu(tab, itemName, nil, rarity) end end
	LoadoutController.closeMenu()
	if from.place == "Level" then
		LevelRewardsController.open(itemName, nil, back)
	elseif from.place == "Shop" then
		ShopController.setOpen(true, from.section, from.id, back)
	else
		CaseController.openMenu(from.id, back)
	end
end

-- For someone who joined while a match runs, or was in a menu when it started; the server answers by giving a team (SpawnService).
local function pressPlay()
	UiSounds.play("Join")
	say("Joining the match!")
	Remotes.get("Play"):FireServer()
end

local function leaveMatch()
	SettingsController.close()
	Remotes.get("LeaveMatch"):FireServer()
end

-- What was finished since the last look. The first look after joining only remembers.
local function findNews()
	local now = player:GetAttribute("Level")
	if now == nil then return end
	local day, quests, questCounts = Quests.readDaily(player)
	for i, quest in quests do
		local key, done = `Day{day}{quest.Id}`, (questCounts[i] or 0) >= quest.Goal
		if done and not questDone[key] and level then table.insert(news, `Quest done: {quest.Text}! +{quest.Stars} Stars`) end
		questDone[key] = done
	end
	local week, bounties, counts = Quests.readWeekly(player)
	for i, bounty in bounties do
		local key, done = `Week{week}{bounty.Id}`, (counts[i] or 0) >= bounty.Goal
		if done and not questDone[key] and level then table.insert(news, `Bounty done: {bounty.Text}! +{bounty.XP} XP`) end
		questDone[key] = done
	end
	if level and now > level then
		local icon = root.Bar.Rewards.Icon
		Juice.overflow(root.Bar.Board, icon, function()
			icon.UIScale.Scale = 1.5
			TweenService:Create(icon.UIScale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end)
		table.insert(news, `You reached level {now}!{LevelRewardsController.levelUp(level, now)}`)
	end
	level = now
	LevelRewardsController.showWaiting()
	if #news > 0 and not message.Pill.Visible and not LevelRewardsController.isOpen() then say(table.remove(news, 1) :: string) end
end

local function badge(frame: any, count: number)
	frame.Visible = count > 0
	frame.Label.Text = if count > 99 then "99+" else tostring(count)
end

local function menuButton(button: any, pressed: () -> ())
	local scale = button.Icon.UIScale
	local function to(size: number) return function() TweenService:Create(scale, QUICK, { Scale = size }):Play() end end
	button.MouseEnter:Connect(to(HOVER))
	button.MouseLeave:Connect(to(1))
	button.SelectionGained:Connect(to(HOVER))
	button.SelectionLost:Connect(to(1))
	button.MouseButton1Down:Connect(to(PRESS))
	button.MouseButton1Up:Connect(to(1))
	button.Activated:Connect(pressed)
end

local function buildQuests()
	local template = gui.Templates.Quest
	for i = 1, 3 do
		local row = template:Clone()
		row.Name, row.Visible = "Quest" .. i, true
		row.Position += UDim2.fromScale(0, (i - 1) * template:GetAttribute("Step"))
		row.Parent = root.Quests
		rows[i] = row
	end
end

local function fit()
	phone = gui.Root.AbsoluteSize.Y < PHONE_HEIGHT
	local scale = if phone then PHONE_SCALE else 1
	for _, block in root:GetChildren() do
		local size: Vector2, at: Vector2 = block:GetAttribute("DesignSize"), block:GetAttribute("DesignPosition")
		if phone then at = block:GetAttribute("PhonePosition") or at end
		block.Size, block.Position = UDim2.fromScale(size.X * scale, size.Y * scale), UDim2.fromScale(at.X, at.Y)
	end
	for name, icon in topIcons do icon:setLabel(if phone then "" else name) end -- no room next to the money
end

local barAbove = false -- the top bar is above Settings

local function refresh()
	local menus = player.PlayerGui :: any
	local voting = menus.MapVote.Root.Sign.Visible
	local result = menus.WinnerScreen.Enabled
	local bare = result or not gui.Enabled or menus.Loadout.Menu.Visible -- a menu is open (the shop and Cases switch this gui off)
	if Icon.topbarEnabled == bare then Icon.setTopbarEnabled(not bare) end
	-- In a match only Settings and Leave Match (and the owner's Admin).
	local lobby = inLobby()
	local show = { Shop = lobby, ["Leave Match"] = not lobby and player.Team ~= nil and round:GetAttribute("State") == "Playing" }
	for name, on in show do
		if topIcons[name].isEnabled ~= on then topIcons[name]:setEnabled(on) end
	end
	if barAbove == lobby then
		barAbove = not lobby
		Icon.setDisplayOrder(if lobby then TOPBAR_ORDER else TOPBAR_MATCH)
	end
	root.Visible = not bare and lobby
	if not root.Visible then
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(root) then GuiService.SelectedObject = nil end
		return
	end

	root.Money.Label.Text = commas(StarsMoment.stars())
	local state = round:GetAttribute("State")
	local left = math.max(math.ceil((round:GetAttribute("EndsAt") or 0) - Workspace:GetServerTimeNow()), 0)
	local sittingOut = state == "Countdown" and player:GetAttribute("SittingOut") == true -- everyone was in a menu: the match waits for Play
	root.Next.Visible = not voting and (state ~= "Countdown" or sittingOut or player.Team == nil) -- the vote sign has its own timer, and the dynamite counts (MatchDynamiteController)
	root.Next.Label.Text = if sittingOut then "Press Play to start"
		elseif state == "Countdown" then `Match starts in <font color="#ffd257">0:{string.format("%02d", left)}</font>`
		elseif state == "Lobby" then "Waiting for players"
		else "Match in progress"

	local canPlay = sittingOut or state == "Playing" and player.Team == nil
	root.PlayRow.Play.Visible = canPlay
	local from, to = if canPlay then 0 else 1, 0 -- what shows of the row goes in the middle: Play, the party, a free spot
	for _, button in PartyController.spots do
		local x = (button:GetAttribute("DesignPosition") :: Vector2).X
		if button.Visible then from, to = math.min(from, x), math.max(to, x + button.Size.X.Scale) end
	end
	local shift = 0.5 - (from + to) / 2
	root.PlayRow.Play.Position = UDim2.fromScale(shift, 0)
	for _, button in PartyController.spots do
		local at = button:GetAttribute("DesignPosition") :: Vector2
		button.Position = UDim2.fromScale(at.X + shift, at.Y)
	end
	root.PlayRow.Visible = not (phone and voting) -- the sign covers it there
	root.Quests.Visible = not phone -- the vote sign makes room for it (MapVoteController)
	root.Quests.Time.Text = PunchCardController.timeLeft()
	local _, quests, counts = Quests.readDaily(player)
	for i, quest in quests do
		local row, progress = rows[i], math.min(counts[i] or 0, quest.Goal)
		row.Icon.Image, row.Label.Text, row.Reward.Text = BountyController.picture(quest), quest.Text, `+{quest.Stars}`
		row.Count.Text = `{progress} / {quest.Goal}`
		row.Bar.Fill.Size, row.Bar.Fill.Visible = UDim2.fromScale(progress / quest.Goal, 1), progress > 0
		row.Bar.Fill.Full.Enabled, row.Bar.Fill.Partly.Enabled = progress == quest.Goal, progress < quest.Goal
	end
	badge(root.Bar.Cases.Badge, CaseMenu.total())
	local reached = (player:GetAttribute("Level") or 1) :: number
	local tier = 1
	for i, from in Progress.LevelTiers do if reached >= from then tier = i end end
	root.Bar.Rewards.Icon.Image, root.Bar.Rewards.Icon.Level.Text = StarterGui.Scoreboard.Templates:GetAttribute("Level" .. tier), tostring(reached)
	findNews()
end

local function buildTopBar()
	Icon.setDisplayOrder(TOPBAR_ORDER)
	Icon.modifyBaseTheme({
		{ "IconLabel", "FontFace", Font.fromEnum(Enum.Font.FredokaOne) },
		{ "IconLabel", "TextSize", 17 },
		{ "IconImageScale", "Value", 0.8 },
	})
	local pressed = { Settings = SettingsController.toggle, Shop = function() openShop() end }
	for i, name in { "Settings", "Shop" } do
		local icon = Icon.new():setName(name):setLabel(name):setImage(root.Bar[name].Icon.Image):setOrder(i):align("Left"):oneClick()
		icon:bindEvent("selected", pressed[name])
		topIcons[name] = icon
	end
	-- Its picture is made of frames (Templates.LeaveIcon); the icon's own image only keeps the place.
	local leave = Icon.new():setName("Leave Match"):setLabel("Leave Match"):setImage(root.Bar.Settings.Icon.Image):align("Right"):oneClick()
	leave:modifyTheme({ "IconImage", "ImageTransparency", 1 })
	leave:bindEvent("selected", leaveMatch)
	local picture = gui.Templates.LeaveIcon:Clone()
	picture.Visible, picture.Parent = true, leave:getInstance("IconImage")
	leave:setEnabled(false)
	topIcons["Leave Match"] = leave
	for name, icon in topIcons do keyBadge(icon, KEYS[name]) end
end

-- Controller: d-pad down goes to Play or the menu buttons, B leaves the buttons. (D-pad up goes to the top bar: TopbarPlus does that.)
local function buildKeys()
	local context = Instance.new("InputContext")
	context.Name = "HudKeys"
	local function key(name: string, code: Enum.KeyCode, pressed: () -> ())
		local action, binding = Instance.new("InputAction"), Instance.new("InputBinding")
		action.Name, action.Type, binding.KeyCode = name, Enum.InputActionType.Bool, code
		binding.Parent, action.Parent = action, context
		action.Pressed:Connect(pressed)
	end
	key("Enter", Enum.KeyCode.DPadDown, function()
		if gui.Enabled and root.Visible and GuiService.SelectedObject == nil then GuiService.SelectedObject = if root.PlayRow.Play.Visible then root.PlayRow.Play else root.Bar.Loadout end
	end)
	key("Leave", Enum.KeyCode.ButtonB, function()
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(root) then GuiService.SelectedObject = nil end
	end)
	local function inSaloon(open: () -> ()): () -> ()
		return function() if root.Visible and not MenuController.isOpen() and UserInputService:GetFocusedTextBox() == nil then open() end end
	end
	key("Shop", KEYS.Shop, inSaloon(function() openShop() end)) -- the same key closes it (ShopController)
	key("Quests", KEYS.Quests, inSaloon(openQuests))
	key("LeaveMatch", KEYS["Leave Match"], function()
		if topIcons["Leave Match"].isEnabled and UserInputService:GetFocusedTextBox() == nil then leaveMatch() end
	end)
	context.Parent = ReplicatedStorage
end

function HudController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
	root = gui:WaitForChild("Root")
	message = player.PlayerGui:WaitForChild("HudMessage") -- its own screen: Shop and Settings also answer inside the other menus
	round = ReplicatedStorage:WaitForChild("Round")
	player.PlayerGui:WaitForChild("Loadout"):WaitForChild("Menu")
	player.PlayerGui:WaitForChild("WinnerScreen")
	player.PlayerGui:WaitForChild("MapVote"):WaitForChild("Root"):WaitForChild("Sign")

	ShopController.say = say
	TradeController.message = say
	LoadoutController.getLocked = getLocked
	buildQuests()
	buildTopBar()
	buildKeys()
	PartyController.buildSpots(root.PlayRow)
	root.PlayRow.Play:SetAttribute("OwnSound", true)
	buttonFx(root.PlayRow.Play, pressPlay)
	buttonFx(root.Money.More, function() openShop("Stars") end)
	CaseMenu.getStars = function()
		CaseController.closeMenu()
		ShopController.setOpen(true, "Stars")
	end
	menuButton(root.Bar.Loadout, function() LoadoutController.openMenu() end)
	menuButton(root.Bar.Rewards, function() LevelRewardsController.open() end)
	menuButton(root.Bar.Cases, function() CaseController.openMenu() end)
	menuButton(root.Bar.Quests, openQuests)
	menuButton(root.Bar.Shop, function() openShop() end)
	menuButton(root.Bar.Settings, SettingsController.toggle)
	menuButton(root.Bar.Ranked, soon("Ranked"))

	gui.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	StarsMoment.changed:Connect(refresh)
	while true do
		refresh()
		task.wait(0.1)
	end
end

return HudController
