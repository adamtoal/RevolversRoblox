--!strict
-- The Level Rewards screen and the "Level up!" moment (UI: adamtoal). Drives the hand-built StarterGui.LevelRewards; the look lives there.
-- Menu, tab Challenges: Ui/ChallengesPage. Tab Level: a rail with every reward (Shared/LevelRewards), and the chosen one large above it. Moment: shown in the lobby for each item a level gave.
-- Only shows things: the server (RewardService) has already given them. Reads the player attributes XP and Level.
-- An item's large picture is its attribute Picture, else its card's Icon. Items without a model yet are left out.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Cases = require(Shared:WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any
local Progress = require(Shared:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any
local Rewards = require(Shared:WaitForChild("Config"):WaitForChild("LevelRewards") :: ModuleScript) :: any
local LevelRewards = require(Shared:WaitForChild("LevelRewards") :: ModuleScript)
local Levels = require(Shared:WaitForChild("Levels") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local Metal = require(Client:WaitForChild("Ui"):WaitForChild("Metal") :: ModuleScript) :: any
local buttonFx = require(Client:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local UiSounds = require(Client.Ui:WaitForChild("UiSounds") :: ModuleScript) :: any
local progressBar = require(Client.Ui:WaitForChild("ProgressBar") :: ModuleScript) :: any
local inLobby = require(Client.Ui:WaitForChild("InLobby") :: ModuleScript) :: any
local ChallengesPage = require(Client.Ui:WaitForChild("ChallengesPage") :: ModuleScript) :: any
local MasteryController = require(script.Parent:WaitForChild("MasteryController") :: ModuleScript) :: any
local PunchCardController = require(script.Parent:WaitForChild("PunchCardController") :: ModuleScript) :: any
local LoadoutController = require(script.Parent:WaitForChild("LoadoutController") :: ModuleScript) :: any

local HIDE = { "Hud", "Scoreboard", "Crosshair", "KillEffects", "KillFeed", "MapVote", "EliminatedBy", "Nameplates" }
local BLUR = 18
local QUICK = TweenInfo.new(0.16, Enum.EasingStyle.Quad)
local POP = TweenInfo.new(0.45, Enum.EasingStyle.Back)
local SPIN, SWAY, SWAY_SPEED = 5, 0.012, 1.3 -- rays in degrees per second; the picture's drift in heights of the screen
local STICK_SCROLL = 1.4 -- rail windows per second

-- What a card says, what the moment says, the button that puts it on, and the card's colours.
local KINDS: { [string]: any } = {
	Revolvers = { "Revolver", "New revolver unlocked", "Equip", ColorSequence.new(Color3.fromHex("8fd0ff"), Color3.fromHex("2563b5")), Color3.fromHex("a8dcff") },
	Characters = { "Outfit", "New outfit unlocked", "Equip", ColorSequence.new(Color3.fromHex("ffd978"), Color3.fromHex("d17d14")), Color3.fromHex("ffe08a") },
	Eliminations = { "Death", "New death unlocked", "Equip", ColorSequence.new(Color3.fromHex("ff9d5c"), Color3.fromHex("b93a18")), Color3.fromHex("ffc08f") },
}
local PLAIN = Color3.fromHex("ffd978") -- the rays behind Stars and cases

local LEVEL_PARTS = { "Preview", "Rays", "Picture", "Badge", "ItemName", "Description", "Box", "RailBack", "Row" } -- of the canvas: only on the tab Level

local LevelRewardsController = {}

type Entry = { level: number, rarity: string?, tab: string?, item: string?, name: string, text: string, picture: string, card: any, face: ColorSequence?, case: string?, stars: number? }

local player = Players.LocalPlayer
local gui: any, menu: any, canvas: any, moment: any, row: any, blur: BlurEffect, menuInput: InputContext
local entries: { Entry } = {}
local chosen: Entry? = nil
local tab = "Level" -- or "Challenges"
local mode = "" -- "" is closed, "Menu" or "Moment"
local whenClosed: (() -> ())? = nil -- runs once when the player closes the menu
local waiting: { Entry } = {} -- unlocks still to be shown
local shown: Entry? = nil -- the one in the moment
local hidden: { ScreenGui } = {}
local homes: { [any]: UDim2 } = {}
local stick = 0

local function commas(n: number): string
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function setBadge(badge: any, level: number)
	local tier = 1
	for i, from in Progress.LevelTiers do if level >= from then tier = i end end
	badge.Image, badge.Label.Text = StarterGui.Scoreboard.Templates:GetAttribute("Level" .. tier), tostring(level)
end

local function xp(): number
	return (player:GetAttribute("XP") or 0) :: number
end

-- What a reward looks like; nil when its model doesn't exist (yet).
local function describe(reward: LevelRewards.Reward): Entry?
	local assets = (ReplicatedStorage :: any).Assets
	if reward.tab then
		local folder = if reward.tab == "Revolvers" then assets.Revolvers elseif reward.tab == "Characters" then assets.Outfits else assets.Effects.DeathEffects
		local item = folder:FindFirstChild(reward.item)
		if item == nil then return nil end
		return {
			level = reward.level, rarity = item:GetAttribute("Rarity"), tab = reward.tab, item = reward.item, card = nil,
			name = item:GetAttribute("DisplayName") or item.Name, text = item:GetAttribute("Description") or "",
			picture = item:GetAttribute("Picture") or item:GetAttribute("Icon") or "", face = KINDS[reward.tab][4],
		}
	elseif reward.case then
		local case = Cases.Cases[reward.case]
		local model = assets.Cases[case.Model]
		return {
			level = reward.level, name = case.DisplayName .. " case", text = "A free case to open", picture = model:GetAttribute("Icon"), card = nil,
			case = reward.case, face = ColorSequence.new(model:GetAttribute("CardLight"), model:GetAttribute("CardDark")),
		}
	end
	return { level = reward.level, name = `{commas(reward.stars :: number)} Stars`, text = "Spend them in the shop", picture = gui:GetAttribute("Stars"), card = nil, stars = reward.stars }
end

---------------------------------------------------------------- the menu

local function cardLook(entry: Entry, on: boolean)
	local style = if on then "Chosen" elseif entry.tab then "Big" else "Small"
	local card = entry.card
	TweenService:Create(card.Box, QUICK, { Position = card:GetAttribute(style .. "Position"), Size = card:GetAttribute(style .. "Size") }):Play()
	card.Box.Rim.BackgroundColor3 = card:GetAttribute(style)
end

local function choose(entry: Entry)
	local before = chosen
	chosen = entry
	if before then cardLook(before, false) end
	cardLook(entry, true)
	setBadge(canvas.Badge, entry.level)
	canvas.ItemName.Text, canvas.Description.Text = entry.name, entry.text
	Metal.dress(canvas.ItemName, entry.rarity or "Gold", true)
	local color = if entry.tab then KINDS[entry.tab][5] else PLAIN
	canvas.Description.TextColor3 = color
	for _, ray in canvas.Rays:GetChildren() do ray.BackgroundColor3 = color end
	canvas.Picture.Image = entry.picture
	canvas.Picture.UIScale.Scale = 0.8
	TweenService:Create(canvas.Picture.UIScale, POP, { Scale = if entry.tab then 1 else 0.8 }):Play()
	canvas.Preview.Visible = entry.tab ~= nil
	local needed = Levels.total(entry.level)
	local earned = xp() >= needed
	canvas.Box.Note.Text = if earned then "Yours!" elseif entry.tab then "Only from leveling up" else `Reach level {entry.level}`
	canvas.Box.Bar.Label.Text = if earned then "Earned" else `{commas(needed - xp())} XP to go`
	progressBar(canvas.Box.Bar.Fill, xp() / needed)
end

-- How far along the rail the line reaches: level by level, through the middle of their cards.
local function drawProgress()
	local level, into, needed = Levels.of(xp())
	local from, to, last = 0, nil :: number?, 0
	for _, entry in entries do
		local at = entry.card.Position.X.Scale + entry.card.Size.X.Scale / 2
		if entry.level <= level then from = at elseif to == nil then to = at end
		last = at
		entry.card.Check.Visible = entry.level <= level
	end
	row.Line.Fill.Size = UDim2.fromScale(if to then from + (to - from) * into / needed else last, 1)
	setBadge(canvas.Bar.Badge, level)
	progressBar(canvas.Bar.XP.Fill, into / needed)
	canvas.Bar.XP.Label.Text = `{commas(into)} / {commas(needed)} XP`
	setBadge(canvas.Bar.Next, level + 1)
end

local function build()
	for _, entry in entries do entry.card:Destroy() end
	table.clear(entries)
	chosen = nil
	for level = 1, Rewards.LastLevel do
		for _, reward in LevelRewards.at(level) do
			local entry = describe(reward)
			if entry then table.insert(entries, entry) end
		end
	end
	local template = gui.Templates.Card
	local wide, gap, edge = template:GetAttribute("Width") :: number, template:GetAttribute("Gap") :: number, template:GetAttribute("Edge") :: number -- pixels of a 1600 wide screen
	local total = 2 * edge + #entries * (wide + gap) - gap
	row.CanvasSize = UDim2.fromScale(total / 1600, 0) -- measured against the row's parent, the canvas
	for i, entry in entries do
		local card = template:Clone()
		card.Name, card.Visible, card.LayoutOrder = tostring(i), true, i
		card.Position, card.Size = UDim2.fromScale((edge + (i - 1) * (wide + gap)) / total, 0), UDim2.fromScale(wide / total, 1)
		local kind = entry.tab and KINDS[entry.tab]
		if kind then card.Box.Face.UIGradient.Color = kind[4] end
		card.Box.Face.Label.Text = if kind then kind[1] else entry.name
		card.Box.Face.Icon.Image = entry.picture
		setBadge(card.Badge, entry.level)
		entry.card = card
		cardLook(entry, false)
		card.Activated:Connect(function() choose(entry) end)
		card.Parent = row
	end
end

-- The next reward worth waiting for: an item. nil when all are had.
local function nextItem(level: number): Entry?
	for _, entry in entries do
		if entry.tab and entry.level > level then return entry end
	end
	return nil
end

---------------------------------------------------------------- open and close

local function setMode(new: string)
	if new == mode then return end
	mode, whenClosed = new, nil
	menuInput.Enabled, blur.Enabled = new ~= "", new ~= ""
	menu.Visible, moment.Visible = new == "Menu", new == "Moment"
	GuiService.TouchControlsEnabled = new == ""
	GuiService.SelectedObject = nil
	if new == "" then
		for _, other in hidden do other.Enabled = true end
		table.clear(hidden)
	end
end

function LevelRewardsController.isOpen(): boolean
	return mode ~= ""
end

function LevelRewardsController.close()
	local back = whenClosed
	setMode("")
	if back then back() end
end

-- The rail runs to both edges of the screen, also where that is wider than 16:9. Returns its width in canvases.
local function fit(): number
	local wide = math.max(menu.AbsoluteSize.X / canvas.AbsoluteSize.X, 1)
	row.Size, row.Position = UDim2.fromScale(wide, row.Size.Y.Scale), UDim2.fromScale((1 - wide) / 2, row.Position.Y.Scale)
	return wide
end

-- "Quests" is the Challenges tab with the quests standing out.
local function showTab(pressed: string)
	local new = if pressed == "Quests" then "Challenges" else pressed
	tab = new
	local level = new == "Level"
	for _, name in LEVEL_PARTS do canvas[name].Visible = level end
	canvas.Preview.Visible = level and chosen ~= nil and chosen.tab ~= nil
	canvas.Challenges.Visible = not level
	for _, button in canvas.Bar.Tabs:GetChildren() do
		if button:IsA("GuiButton") then button.Lit.Visible = button.Name == new end
	end
	if not level then ChallengesPage.draw() end
	ChallengesPage.spot(pressed == "Quests")
end

-- itemName: the reward to start at; without it the next item to earn. newTab: "Level", "Challenges" or "Quests". closed: runs once when the player closes it.
function LevelRewardsController.open(itemName: string?, newTab: string?, closed: (() -> ())?)
	if not inLobby() or player:GetAttribute("Level") == nil then return end
	build()
	drawProgress()
	setMode("Menu")
	whenClosed = closed
	local start = nextItem(player:GetAttribute("Level") :: number) or entries[#entries]
	for _, entry in entries do if itemName and entry.item == itemName then start = entry end end
	choose(start)
	showTab(newTab or "Level")
	local total, wide = row.CanvasSize.X.Scale, fit()
	local at = (start.card.Position.X.Scale + start.card.Size.X.Scale / 2) * total - wide / 2 -- in canvases: the chosen one in the middle
	row.CanvasPosition = Vector2.new(math.clamp(at, 0, math.max(total - wide, 0)) * canvas.AbsoluteSize.X, 0)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = if tab == "Level" then start.card else canvas.Bar.Tabs.Challenges end
end

local function preview()
	local entry = chosen
	if entry == nil or entry.tab == nil then return end
	setMode("")
	LoadoutController.openMenu(entry.tab, entry.item, function() LevelRewardsController.open(entry.item) end)
end

---------------------------------------------------------------- the moment

local function pop(object: any, wait: number)
	local scale = object.UIScale
	scale.Scale = 0
	TweenService:Create(scale, TweenInfo.new(POP.Time, POP.EasingStyle, Enum.EasingDirection.Out, 0, false, wait), { Scale = 1 }):Play()
end

-- What comes after a level that is more than Stars: an item or a case. nil when all are had. Also the level of the one before it.
function LevelRewardsController.prizeAfter(level: number): (Entry?, number)
	local before = 1
	for n = 2, Rewards.LastLevel do
		for _, reward in LevelRewards.at(n) do
			local entry = if reward.stars then nil else describe(reward)
			if entry == nil then continue end
			if n > level then return entry, before end
			before = n
		end
	end
	return nil, before
end

local function showNext()
	local entry = table.remove(waiting, 1)
	shown = entry
	if entry == nil then
		setMode("")
		return
	end
	local stage, kind = moment.Canvas, KINDS[entry.tab :: string]
	setBadge(stage.Badge, entry.level)
	stage.Kind.Text, stage.ItemName.Text, stage.Picture.Image, stage.Wear.Top.Label.Text = kind[2], entry.name, entry.picture, kind[3]
	Metal.dress(stage.ItemName, entry.rarity or "Gold", true)
	for _, ray in stage.Rays:GetChildren() do ray.BackgroundColor3 = PLAIN end
	local nextOne = LevelRewardsController.prizeAfter(player:GetAttribute("Level") :: number)
	stage.Next.Visible = nextOne ~= nil
	if nextOne then
		stage.Next.Label.Text, stage.Next.Level.Text = "Next: " .. nextOne.name, `Level {nextOne.level}`
		stage.Next.Face.Icon.Image = nextOne.picture
		stage.Next.Face.UIGradient.Color = nextOne.face :: ColorSequence
		local had = Levels.total(entry.level)
		progressBar(stage.Next.Bar.Fill, (xp() - had) / (Levels.total(nextOne.level) - had))
	end
	setMode("Moment")
	UiSounds.play("Reward")
	pop(stage.Title, 0)
	pop(stage.Badge, 0.1)
	pop(stage.Picture, 0.25)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = stage.Wear end
end

-- Shows the unlocks that are waiting, if any. HudController calls this whenever the lobby HUD is on screen.
function LevelRewardsController.showWaiting()
	if #waiting == 0 or mode ~= "" then return end
	build() -- for what comes next
	showNext()
end

-- The player went from one level to another: remembers the items for showWaiting. Returns all it gave.
function LevelRewardsController.levelUp(from: number, to: number): { Entry }
	local gave = {}
	for level = from + 1, to do
		for _, reward in LevelRewards.at(level) do
			local entry = describe(reward)
			if entry == nil then continue end
			table.insert(gave, entry)
			if entry.tab then table.insert(waiting, entry) end
		end
	end
	return gave
end

---------------------------------------------------------------- every frame

local function render(dt: number)
	if mode == "" then return end
	if not inLobby() then -- a match began: what wasn't seen waits until after it
		if mode == "Moment" and shown then table.insert(waiting, 1, shown) end
		setMode("")
		return
	end
	for _, name in HIDE do
		local other = player.PlayerGui:FindFirstChild(name)
		if other and other:IsA("ScreenGui") and other.Enabled then
			other.Enabled = false
			if not table.find(hidden, other) then table.insert(hidden, other) end
		end
	end
	UserInputService.MouseBehavior, UserInputService.MouseIconEnabled = Enum.MouseBehavior.Default, true
	local stage = if mode == "Menu" then canvas else moment.Canvas
	if mode == "Menu" and math.abs(stick) > 0.15 then row.CanvasPosition += Vector2.new(stick * STICK_SCROLL * canvas.AbsoluteSize.X * dt, 0) end
	if mode == "Menu" then
		canvas.Bar.Tabs.Challenges.Badge.Visible = PunchCardController.ready()
		if tab == "Challenges" then ChallengesPage.render() end
	end
	if GuiService.ReducedMotionEnabled then return end
	stage.Rays.Rotation = (stage.Rays.Rotation + SPIN * dt) % 360
	stage.Picture.Position = homes[stage.Picture] + UDim2.fromScale(0, math.sin(os.clock() * SWAY_SPEED) * SWAY)
end

local function buildInput()
	local K = Enum.KeyCode
	menuInput = Instance.new("InputContext")
	menuInput.Name, menuInput.Priority, menuInput.Sink, menuInput.Enabled = "LevelRewardsMenu", 5050, true, false
	local function action(name: string, kind: Enum.InputActionType, keys: { Enum.KeyCode }): InputAction
		local new = Instance.new("InputAction")
		new.Name, new.Type = name, kind
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode, binding.Parent = key, new
		end
		new.Parent = menuInput
		return new
	end
	-- While it is open this swallows the gameplay keys and the other menus' keys.
	action("Block", Enum.InputActionType.Bool, { K.W, K.A, K.S, K.D, K.Up, K.Down, K.Left, K.Right, K.Space, K.LeftControl, K.LeftShift, K.Q, K.E, K.C, K.L, K.J, K.N, K.V, K.MouseLeftButton, K.ButtonR2, K.ButtonL2 })
	action("Close", Enum.InputActionType.Bool, { K.ButtonB, K.I }).Pressed:Connect(function()
		if mode == "Moment" then showNext() else LevelRewardsController.close() end
	end)
	action("Tab", Enum.InputActionType.Bool, { K.ButtonL1, K.ButtonR1 }).Pressed:Connect(function()
		if mode == "Menu" then showTab(if tab == "Level" then "Challenges" else "Level") end
	end)
	action("Scroll", Enum.InputActionType.Direction2D, { K.Thumbstick2 }).StateChanged:Connect(function(value: any) stick = value.X end)
	menuInput.Parent = ReplicatedStorage
end

function LevelRewardsController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("LevelRewards")
	menu, moment = gui:WaitForChild("Menu"), gui:WaitForChild("Moment")
	canvas = menu:WaitForChild("Canvas")
	row = canvas:WaitForChild("Row")
	homes[canvas.Picture], homes[moment.Canvas.Picture] = canvas.Picture.Position, moment.Canvas.Picture.Position
	blur = Instance.new("BlurEffect")
	blur.Name, blur.Size, blur.Enabled, blur.Parent = "LevelRewardsBlur", BLUR, false, Lighting
	buildInput()
	buttonFx(canvas.Bar.Close, LevelRewardsController.close)
	buttonFx(canvas.Preview, preview)
	for _, button in canvas.Bar.Tabs:GetChildren() do
		if button:IsA("GuiButton") then button.Activated:Connect(function() showTab(button.Name) end) end
	end
	ChallengesPage.start(canvas:WaitForChild("Challenges"), gui.Templates, function(gun: string)
		setMode("")
		MasteryController.open(gun, function() LevelRewardsController.open(nil, "Challenges") end)
	end)
	-- What the page shows; the punch card draws itself every frame.
	local function changed() if mode == "Menu" and tab == "Challenges" then ChallengesPage.draw() end end
	for _, name in { "Quests", "Bounties", "Medals", "EquippedRevolvers" } do player:GetAttributeChangedSignal(name):Connect(changed) end
	MasteryController.onChange = changed
	buttonFx(moment.Canvas.Later, showNext)
	buttonFx(moment.Canvas.Wear, function()
		if shown then Remotes.get("Equip"):FireServer(shown.tab, shown.item) end
		showNext()
	end)
	menu:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	player:GetAttributeChangedSignal("XP"):Connect(function() if mode == "Menu" then drawProgress() end end)
	RunService:BindToRenderStep("LevelRewards", Enum.RenderPriority.Camera.Value + 3, render)
	Downloads.later(Downloads.MENUS, { gui })
end

return LevelRewardsController
