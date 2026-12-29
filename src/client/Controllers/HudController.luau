--!strict
-- The lobby HUD (UI: adamtoal): money, daily quests, weekly bounties, medals, Play and the menu buttons. Drives the hand-built StarterGui.Hud; the look lives there.
-- Hidden during a match. Settings and Shop are also in the top bar (Packages/TopbarPlus, not our code), which the winner screen and the menus hide.
-- Reads the player attributes in Config/Progress (set by ProgressService and CaseService) and State, EndsAt on ReplicatedStorage.Round.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progress = require(Shared:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any
local Medals = require(Shared.Config:WaitForChild("Medals") :: ModuleScript) :: any
local Cases = require(Shared.Config:WaitForChild("Cases") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local Icon = require(Client:WaitForChild("Packages"):WaitForChild("TopbarPlus") :: ModuleScript) :: any
local buttonFx = require(Client:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local inLobby = require(Client.Ui:WaitForChild("InLobby") :: ModuleScript) :: any
local CaseMenu = require(Client.Ui:WaitForChild("CaseMenu") :: ModuleScript) :: any
local CaseController = require(script.Parent:WaitForChild("CaseController") :: ModuleScript) :: any
local Bounties = require(Shared:WaitForChild("Bounties") :: ModuleScript) :: any
local BountyController = require(script.Parent:WaitForChild("BountyController") :: ModuleScript) :: any
local LevelRewards = require(Shared:WaitForChild("LevelRewards") :: ModuleScript) :: any
local LevelRewardsController = require(script.Parent:WaitForChild("LevelRewardsController") :: ModuleScript) :: any
local LoadoutController = require(script.Parent:WaitForChild("LoadoutController") :: ModuleScript) :: any
local MapVoteController = require(script.Parent:WaitForChild("MapVoteController") :: ModuleScript) :: any
local MedalCaseController = require(script.Parent:WaitForChild("MedalCaseController") :: ModuleScript) :: any
local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript) :: any
local ShopController = require(script.Parent:WaitForChild("ShopController") :: ModuleScript) :: any

local PHONE_HEIGHT, PHONE_SCALE = 560, 1.35 -- small screens: everything a bit bigger, and the quests start folded
local ALONE_SHIFT = 0.385 -- of the Play row: how far the two round buttons move left without Play
local SAY_TIME = 2 -- seconds a message stays
local DAY = Progress.DaySeconds
local ANSWER_WAIT = 5 -- seconds to wait for the daily case
local TOPBAR_ORDER = 30 -- above every menu (Cases is 25)
local HOVER, PRESS = 1.1, 0.94 -- size of a menu button's picture
local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local HudController = {}

local player = Players.LocalPlayer
local gui: any, root: any, message: any, round: any
local rows: { [string]: any } = {}
local topIcons: { [string]: any } = {}
local questsOpen: boolean? = nil -- nil until the player presses Quests: open, except on a phone
local phone = false
local said = 0
local news: { string } = {} -- quests and levels finished, told one by one in the lobby
local level: number? = nil -- as last shown; nil until the player's data has loaded
local questDone: { [string]: boolean } = {} -- by a quest's Id, or a bounty's week and Id
local claiming = false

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

local function openShop(at: string?)
	if root.Visible then ShopController.setOpen(true, at) else say("The shop is open in the lobby") end
end

-- From the Loadout, for something the player doesn't own yet: a level reward is on its own screen, a death or an outfit is in the shop, a skin in the first case that holds it.
local function getLocked(tab: string, itemName: string)
	if not inLobby() then
		say("You can get this in the lobby")
		return
	end
	LoadoutController.closeMenu()
	if LevelRewards.levelOf(tab, itemName) then
		LevelRewardsController.open(itemName)
		return
	end
	if tab ~= "Revolvers" then
		ShopController.setOpen(true, if tab == "Characters" then "Outfits" else "Deaths")
		return
	end
	local found: string? = nil
	for caseId, case in Cases.Cases do
		if table.find(case.Skins, itemName) and (found == nil or case.Order < Cases.Cases[found].Order) then found = caseId end
	end
	CaseController.openMenu(found)
end

-- Only for someone who joined while a match runs; the server answers by giving a team (SpawnService).
local function pressPlay()
	say("Joining the match!")
	Remotes.get("Play"):FireServer()
end

local function invite()
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	if ok and can then
		SocialService:PromptGameInvite(player)
	else
		say("You can't invite friends right now")
	end
end

local function untilTomorrow(): string
	local rest = DAY - math.floor(Workspace:GetServerTimeNow()) % DAY -- a new day starts at midnight UTC
	return string.format("%02d:%02d:%02d", rest // 3600, rest // 60 % 60, rest % 60)
end

local function dailyReady(): boolean
	local claimed = player:GetAttribute("DailyCase")
	return claimed ~= nil and claimed < Workspace:GetServerTimeNow() // DAY
end

-- Claims today's free case and shows it in the cases menu, ready to open.
local function pressDaily()
	if claiming then return end
	if not dailyReady() then
		say(if player:GetAttribute("DailyCase") then `Next free case in {untilTomorrow()}` else "Your data is still loading")
		return
	end
	claiming = true
	Remotes.get("ClaimDailyCase"):FireServer()
	local asked = os.clock()
	while dailyReady() and os.clock() - asked < ANSWER_WAIT do task.wait() end
	claiming = false
	if dailyReady() then say("That didn't work. Try again") elseif root.Visible then CaseController.openMenu(Progress.DailyCase) end
end

-- What was finished since the last look. The first look after joining only remembers.
local function findNews()
	local now = player:GetAttribute("Level")
	if now == nil then return end
	for _, quest in Progress.Quests do
		local done = (player:GetAttribute("Quest_" .. quest.Id) or 0) >= quest.Goal
		if done and not questDone[quest.Id] and level then table.insert(news, `Quest done: {quest.Text}! +{quest.Stars} Stars`) end
		questDone[quest.Id] = done
	end
	local week, counts = Bounties.read(player)
	for i, bounty in if week then Bounties.of(week) else {} do
		local key, done = week .. bounty.Id, counts[i] >= bounty.Goal
		if done and not questDone[key] and level then table.insert(news, `Bounty done: {bounty.Text}! +{bounty.XP} XP`) end
		questDone[key] = done
	end
	if level and now > level then table.insert(news, `You reached level {now}!{LevelRewardsController.levelUp(level, now)}`) end
	level = now
	LevelRewardsController.showWaiting()
	if #news > 0 and not message.Pill.Visible and not LevelRewardsController.isOpen() then say(table.remove(news, 1) :: string) end
end

-- The vote sign hides the quests, the daily case and the bounties, so this puts it away first.
local function pressQuests()
	local voting = (player.PlayerGui :: any).MapVote.Root.Sign.Visible
	questsOpen = voting or not root.Quests.Visible
	if voting then MapVoteController.hide() end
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
	for i, quest in Progress.Quests do
		local row = template:Clone()
		row.Name, row.Visible = quest.Id, true
		row.Position += UDim2.fromScale(0, (i - 1) * template:GetAttribute("Step"))
		row.Label.Text, row.Reward.Text = quest.Text, `+{quest.Stars}`
		row.Icon.Image = gui.Templates:GetAttribute(quest.Id) or ""
		row.Parent = root.Quests
		rows[quest.Id] = row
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

local function refresh()
	local menus = player.PlayerGui :: any
	local voting = menus.MapVote.Root.Sign.Visible
	local result = menus.WinnerScreen.Enabled
	local bare = result or not gui.Enabled or menus.Loadout.Menu.Visible -- a menu is open (the shop and Cases switch this gui off)
	if Icon.topbarEnabled == bare then Icon.setTopbarEnabled(not bare) end
	root.Visible = not bare and inLobby()
	if not root.Visible then
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(root) then GuiService.SelectedObject = nil end
		return
	end

	root.Money.Label.Text = commas(player:GetAttribute("Stars") or 0)
	local state = round:GetAttribute("State")
	local left = math.max(math.ceil((round:GetAttribute("EndsAt") or 0) - Workspace:GetServerTimeNow()), 0)
	root.Next.Visible = not voting -- the vote sign has its own timer
	root.Next.Label.Text = if state == "Countdown" then `Match starts in <font color="#ffd257">0:{string.format("%02d", left)}</font>`
		elseif state == "Lobby" then "Waiting for players"
		else "Match in progress"

	local canPlay = state == "Playing" and player.Team == nil
	root.PlayRow.Play.Visible = canPlay
	for _, button in { root.PlayRow.Face, root.PlayRow.Invite } do -- in the middle when Play isn't there
		local at = button:GetAttribute("DesignPosition") :: Vector2
		button.Position = UDim2.fromScale(at.X - (if canPlay then 0 else ALONE_SHIFT), at.Y)
	end
	root.PlayRow.Visible = not (phone and voting) -- the sign covers it there
	local open = if questsOpen == nil then not phone else questsOpen
	root.Quests.Visible = open and not voting
	root.Daily.Visible = not voting and not (phone and open)
	root.Quests.Time.Text = untilTomorrow()
	local ready = dailyReady()
	root.Daily.Top.Small.Text = if ready then "Ready to open!" else `Next in {untilTomorrow()}`
	badge(root.Daily.Badge, if ready then 1 else 0)
	root.Bounties.Visible, root.Medals.Visible = root.Daily.Visible, root.Daily.Visible
	root.Medals.Top.Small.Text = `{MedalCaseController.found()} of {#Medals.List} found`
	root.Bounties.Top.Small.Text = BountyController.timeLeft()
	for _, quest in Progress.Quests do
		local row, progress = rows[quest.Id], math.clamp(player:GetAttribute("Quest_" .. quest.Id) or 0, 0, quest.Goal)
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
	for i, name in { "Settings", "Shop" } do
		local icon = Icon.new():setName(name):setLabel(name):setImage(root.Bar[name].Icon.Image):setOrder(i):align("Left"):oneClick()
		icon:bindEvent("selected", if name == "Shop" then function() openShop() end else SettingsController.toggle)
		topIcons[name] = icon
	end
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
	LoadoutController.getLocked = getLocked
	buildQuests()
	buildTopBar()
	buildKeys()
	root.PlayRow.Face.Picture.Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`
	buttonFx(root.PlayRow.Play, pressPlay)
	buttonFx(root.Money.More, function() openShop("Stars") end)
	CaseMenu.getStars = function()
		CaseController.closeMenu()
		ShopController.setOpen(true, "Stars")
	end
	buttonFx(root.Daily, pressDaily)
	buttonFx(root.Bounties, BountyController.open)
	buttonFx(root.Medals, MedalCaseController.open)
	root.PlayRow.Invite.Activated:Connect(invite)
	menuButton(root.Bar.Loadout, function() LoadoutController.openMenu() end)
	menuButton(root.Bar.Rewards, function() LevelRewardsController.open() end)
	menuButton(root.Bar.Cases, function() CaseController.openMenu() end)
	menuButton(root.Bar.Quests, pressQuests)
	menuButton(root.Bar.Shop, function() openShop() end)
	menuButton(root.Bar.Settings, SettingsController.toggle)
	menuButton(root.Bar.Ranked, soon("Ranked"))

	gui.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	while true do
		refresh()
		task.wait(0.1)
	end
end

return HudController
