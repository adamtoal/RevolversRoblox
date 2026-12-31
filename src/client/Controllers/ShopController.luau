--!strict
-- The shop (UI and code: adamtoal). Drives the hand-built StarterGui.Shop; the look lives there, what moves is in Ui/ShopArt, Ui/ShopDeaths and Ui/ShopOutfits.
-- One long page; the tabs jump to a part of it. HudController opens it.
-- The server decides every purchase (CaseService for a case that costs Stars, ShopService for the rest); this shows what came of it.
-- Whatever holds a random skin shows its exact chances before it can be paid with Robux: in the Cases menu.
-- A player whose country restricts that (attribute PaidRandom) sees no Robux price on them, and no Stars for sale: that section is the last
-- one on the page, so it is simply cut off.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Cases = require(Config:WaitForChild("Cases") :: ModuleScript) :: any
local Shop = require(Config:WaitForChild("Shop") :: ModuleScript) :: any
local Motion = (require(Config:WaitForChild("UiMotion") :: ModuleScript) :: any).ShopCards
local Remotes = require(ReplicatedStorage.Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local Ui = script.Parent.Parent:WaitForChild("Ui")
local Owned = require(ReplicatedStorage.Shared:WaitForChild("Owned") :: ModuleScript)
local Products = require(ReplicatedStorage.Shared:WaitForChild("Products") :: ModuleScript) :: any
local BuyMoment = require(Ui:WaitForChild("BuyMoment") :: ModuleScript) :: any
local robuxWindow = require(Ui:WaitForChild("RobuxWindow") :: ModuleScript) :: any
local StarsMoment = require(Ui:WaitForChild("StarsMoment") :: ModuleScript) :: any
local buttonFx = require(Ui:WaitForChild("ButtonFx") :: ModuleScript) :: any
local CaseCards = require(Ui:WaitForChild("CaseCards") :: ModuleScript) :: any
local CaseMenu = require(Ui:WaitForChild("CaseMenu") :: ModuleScript) :: any
local CaseSounds = require(Ui:WaitForChild("CaseSounds") :: ModuleScript) :: any
local Juice = require(Ui:WaitForChild("Juice") :: ModuleScript) :: any
local Metal = require(Ui:WaitForChild("Metal") :: ModuleScript) :: any
local RobuxPrice = require(Ui:WaitForChild("RobuxPrice") :: ModuleScript) :: any
local ShopArt = require(Ui:WaitForChild("ShopArt") :: ModuleScript) :: any
local ShopDeaths = require(Ui:WaitForChild("ShopDeaths") :: ModuleScript) :: any
local ShopPack = require(Ui:WaitForChild("ShopPack") :: ModuleScript) :: any
local ShopStage = require(Ui:WaitForChild("ShopStage") :: ModuleScript) :: any
local ShopOutfits = require(Ui:WaitForChild("ShopOutfits") :: ModuleScript) :: any
local UiSounds = require(Ui:WaitForChild("UiSounds") :: ModuleScript) :: any
local inLobby = require(Ui:WaitForChild("InLobby") :: ModuleScript) :: any
local LoadoutController = require(script.Parent:WaitForChild("LoadoutController") :: ModuleScript) :: any
local CaseController = require(script.Parent:WaitForChild("CaseController") :: ModuleScript) :: any

local SECTIONS = { "Featured", "Cases", "Bundles", "Outfits", "Deaths", "Stars" }
local HIDE = { "Hud", "Scoreboard", "Crosshair", "KillEffects", "KillFeed", "MapVote", "EliminatedBy" }
local WIDE, HIGH, BAR = 1600, 900, 104 -- the screen this was drawn on, and its top bar
local SCROLL = 0.45 -- seconds to a section
local BLUR = 16
local POINT, POINT_SIZE = 0.56, 0.06 -- a card someone was sent to swells twice: seconds each, how much
local ENTER = TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local QUICK = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local STARS = { Color3.fromHex("ffd257"), Color3.fromHex("fff3b0"), Color3.fromHex("f59a0c") }
local SAND = { Color3.fromHex("e8d0a0"), Color3.fromHex("d8b878") }
local BEATS: { [string]: { any } } = { -- over an outfit's act: how many, what, colours, speed from and to, angle from and to, pull down, how high on the card
	grave = { 14, "dust", { Color3.fromHex("2f6a62"), Color3.fromHex("14383a") }, 60, 300, -2.7, -0.44, 620, 0.76 },
	moon = { 12, "dust", { Color3.fromHex("e6ebfa"), Color3.fromHex("aab4d6") }, 40, 210, -3, -0.14, 130, 0.76 },
	stamp = { 8, "dust", SAND, 40, 190, -2.9, -0.24, 260, 0.76 },
	star = { 18, "star", STARS, 120, 380, 0, 6.3, 120, 0.42 },
	flower = { 26, "dust", { Color3.fromHex("f2b824"), Color3.fromHex("2fa7a0"), Color3.fromHex("e2452f"), Color3.fromHex("f07fb0") }, 160, 430, 0, 6.3, 380, 0.42 },
	shot = { 1, "flash", { Color3.fromHex("fff3a8") }, 0, 0, 0, 1, 0, 0.4 },
	steam = { 10, "puff", { Color3.new(1, 1, 1) }, 30, 150, -2.4, -0.7, -120, 0.24 },
	cloud = { 34, "puff", { Color3.new(1, 1, 1) }, 20, 300, 0, 6.3, -60, 0.5 },
	smoke = { 40, "puff", { Color3.fromHex("6d5f7a"), Color3.fromHex("4b4058") }, 20, 330, 0, 6.3, -60, 0.5 },
	rock = { 12, "dust", { Color3.fromHex("8a6a50"), Color3.fromHex("5c4334") }, 120, 380, -2.8, -0.3, 900, 0.72 },
	gold = { 30, "star", STARS, 160, 520, -2.9, -0.24, 700, 0.7 },
}
local GOO = { Color3.fromHex("8dff4a"), Color3.fromHex("d9ff7a"), Color3.new(1, 1, 1) }
local GET_STARS, GET_TIME = "Get Stars", 4 -- on a button that costs more than the player has, for so many seconds
local GREY, PLAIN = Color3.fromHex("a8a8a8"), Color3.new(1, 1, 1)
local PROBLEMS: { [string]: string } = {
	NotLoaded = "Your data isn't loaded, so nothing was bought",
	NotForSale = "This isn't on sale yet",
	Restricted = "This can't be sold in your country",
	Owned = "You already own this",
	TooFewStars = "You don't have enough Stars",
}
-- How a card arrives: pixels it comes from, and its first size.
local ARRIVE: { [string]: any } = {
	Hero = { 0, 0, 0.94 }, HeroPortal = { 130, -40, 0.94 }, HeroMythic = { 130, 60, 0.94 }, Hellfire = { 0, 90, 0.9 }, Mirage = { 0, 0, 1.08 }, Mythic = { 0, 120, 0.96 }, Outlaw = { 150, 0, 0.94 }, HighRoller = { 0, 60, 0.75 }, Frostbite = { 0, -90, 0.94 },
	PortalPack = { 0, -100, 0.95 }, Undertaker = { 0, 110, 0.94 }, Timber = { 0, -70, 0.9 }, Spinout = { 0, 0, 0.7 }, Blowback = { 140, 0, 0.94 },
	BoneRider = { 0, 130, 0.96 }, StarRider = { 0, -120, 0.9 }, Vaquero = { 0, 0, 0.72 }, RodeoStar = { 130, -50, 0.94 }, Handful = { 0, 90, 0.94 }, Sack = { 0, 0, 0.75 }, Strongbox = { 0, -90, 0.94 }, Vault = { 130, 0, 0.94 }, Bandit = { -150, 0, 0.96 }, BountyHunter = { 0, 0, 1.12 }, Engineer = { 160, 0, 0.94 }, Prospector = { 0, 100, 0.88 },
}

local ShopController = {}
ShopController.say = function(_text: string) end -- set by HudController

local player = Players.LocalPlayer
local gui: any, menu: any, page: any, bar: any
local isOpen = false
local whenClosed: (() -> ())? = nil -- runs once when the player closes the shop
local time = 0
local unit = 1 -- screen pixels in one pixel of the drawing
local section = ""
local scrolling: Tween? = nil
local cards: { any } = {}
local dark, room = Color3.new(), Color3.new() -- the colour behind the cards
local stages: { [string]: any } = {} -- by section: where its figures are drawn
local tops: { any } = {}
local blur: BlurEffect
local hidden: { ScreenGui } = {}
local menuInput: InputContext
local buying: any = nil -- the button of the purchase that is running
local dressers: { () -> () } = {}
local places: { [string]: { button: any, top: any } } = {} -- where each item is sold
local starsShown = 0
local refused = false -- the purchase that is running was turned down

local function commas(n: number): string
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function stars(): number
	return (player:GetAttribute("Stars") or 0) :: number
end

---------------------------------------------------------------- page and tabs

local function mayBuyRandom(): boolean
	return player:GetAttribute("PaidRandom") == true
end

local function shownSections(): number
	return if mayBuyRandom() then #SECTIONS else #SECTIONS - 1
end

local function fit()
	local size = menu.AbsoluteSize
	if size.X <= 0 then return end
	unit = math.min(size.X / WIDE, size.Y / HIGH)
	local tall = BAR * unit
	bar.Size = UDim2.new(1, 0, 0, tall)
	page.Position, page.Size = UDim2.new(0.5, -WIDE * unit / 2, 0, tall), UDim2.new(0, WIDE * unit, 1, -tall)
	local all = page:GetAttribute("Tall") :: number
	page.CanvasSize = UDim2.fromOffset(0, (if mayBuyRandom() then all else page:GetAttribute("TallNoStars")) * unit)
	page.List.Size = UDim2.new(1, 0, 0, all * unit)
	bar.Tabs.Stars.Visible, bar.Money.More.Visible = mayBuyRandom(), mayBuyRandom()
	for _, object in page.List:GetChildren() do if object.Name:find("^Stars") or object:GetAttribute("Kind") == "Stars" then object.Visible = mayBuyRandom() end end
	page.ScrollBarThickness = math.ceil(8 * unit)
	for _, d in page:GetDescendants() do if d.Name == "Rim" and d:IsA("ImageLabel") then d.SliceScale = 0.5 * unit end end
	-- Next to Roblox's own buttons in the top left corner, clear of a notch.
	local inset, notch = GuiService.TopbarInset, -menu.AbsolutePosition.X -- the menu also covers the notch, the inset doesn't
	local left = math.max(size.X / 2 - (WIDE / 2 - 40) * unit, inset.Min.X + notch + 6)
	local right = math.min(size.X / 2 + (WIDE / 2 - 40) * unit, if inset.Max.X + notch > size.X / 2 then inset.Max.X + notch - 6 else size.X)
	local function put(object: any, x: number, k: number)
		local design = object:GetAttribute("Design") :: Vector2
		object.Size = UDim2.fromOffset(design.X * unit * k, design.Y * unit * k)
		object.Position = UDim2.new(0, x, 0.47, -design.Y * unit * k / 2)
	end
	put(bar.Close, right - 62 * unit, 1)
	put(bar.Money, right - 248 * unit, 1)
	local from, to = left, right - 268 * unit
	local wide = bar.Tabs:GetAttribute("Design").X * unit
	local k = math.min(1, (to - from) / wide)
	put(bar.Tabs, math.max(from, math.min(size.X / 2 - wide * k / 2, to - wide * k)), k)
end

local function mark(name: string)
	if name == section then return end
	local tab, from = bar.Tabs[name], bar.Tabs:FindFirstChild(section)
	section = name
	if from and isOpen then -- the plate slides over, the picture hops
		Juice.filter(tab, from, "Slide")
		Juice.play(tab.Icon, Motion.HopTime, function(u: number)
			local up = math.sin(math.min(u * 1.5, 1) * math.pi)
			return 0, -up * Motion.Hop * unit, 1 - 0.06 * up, 1 + 0.1 * up, 0
		end)
	end
	for _, other in SECTIONS do
		bar.Tabs[other].Lit.Visible = other == name
		TweenService:Create(bar.Tabs[other].Icon.UIScale, QUICK, { Scale = if other == name then 1.08 else 1 }):Play()
	end
end

local function sectionTop(name: string): number
	return if name == "Featured" then 0 else (page.List[name .. "Title"].Position.Y.Scale * page:GetAttribute("Tall") - 21) * unit
end

local function jump(name: string)
	CaseSounds.play("Tab")
	local last = page.AbsoluteCanvasSize.Y - page.AbsoluteWindowSize.Y
	if scrolling then scrolling:Cancel() end
	GuiService.SelectedObject = nil
	local move = TweenService:Create(page, TweenInfo.new(SCROLL, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { CanvasPosition = Vector2.new(0, math.clamp(sectionTop(name), 0, math.max(last, 0))) })
	scrolling = move
	move:Play()
	mark(name)
	move.Completed:Once(function() if scrolling == move then scrolling = nil end end)
end

local function step(by: number) -- one section on or back
	jump(SECTIONS[math.clamp((table.find(SECTIONS, section) or 1) + by, 1, shownSections())])
end

local function followScroll()
	if scrolling then return end
	local y, now = page.CanvasPosition.Y, SECTIONS[1]
	for i = 1, shownSections() do if sectionTop(SECTIONS[i]) - y < 300 * unit then now = SECTIONS[i] end end
	if y + page.AbsoluteWindowSize.Y > page.AbsoluteCanvasSize.Y - 8 then now = SECTIONS[shownSections()] end
	mark(now)
end

---------------------------------------------------------------- the card under the mouse

local function settle(card: any) -- where it belongs, at once
	card.waiting, card.settled, card.hover, card.speed, card.point = false, 0, 0, 0, nil
	card.frame.Position, card.frame.UIScale.Scale = card.home, 1
end

-- The card someone points at grows, a light runs over it, its item leaps out of the frame and its price buttons wobble.
local function stepHover(card: any, over: boolean, dt: number)
	if time < card.settled or card.waiting then return end -- still arriving
	if over and not card.over then
		card.kickAt = time + Motion.KickFirst
		Juice.sweep(card.top.frame)
		Juice.stars(card.frame, card.sparks)
		if card.frame:GetAttribute("Kind") == "Stars" then ShopArt.spray(card.top, card.top.w / 2, card.top.h * 0.42, 12, "coin", { PLAIN }, 260, 620, -2.5, -0.64, 900) end
		if card.prize then card.prize.frame.ZIndex = 8 end
		if card.front then card.front.Rim.Parent = card.frame end -- the figure stands in front of its frame now
	elseif card.over and not over then
		if card.prize then card.prize.frame.ZIndex = 5 end
		if card.front then card.frame.Rim.Parent = card.front end
	end
	card.over = over
	if over and time > card.kickAt then
		card.kickAt = time + Motion.KickEvery
		for _, kick in card.kicks do kick(Motion.Kick) end
	end
	local swell = 0
	if card.point then
		local t = time - card.point
		if t >= POINT * 2 then card.point = nil elseif t > 0 then swell = POINT_SIZE * math.sin(t / POINT * math.pi) ^ 2 end
	elseif not over and card.hover == 0 then
		return
	end
	local goal, step = if over then 1 else 0, math.min(dt, 1 / 30)
	card.speed += ((goal - card.hover) * Motion.Stiff - card.speed * Motion.Damp) * step
	card.hover += card.speed * step
	if math.abs(goal - card.hover) + math.abs(card.speed) < 0.002 then card.hover, card.speed = goal, 0 end
	local size, more = card.frame.Size, card.hover * math.min(Motion.Grow, Motion.GrowMost / (card.frame.Size.X.Scale * WIDE)) + swell
	card.frame.UIScale.Scale = 1 + more
	card.frame.Position = card.home - UDim2.fromScale(size.X.Scale * more / 2, size.Y.Scale * more / 2) -- from its middle
end

---------------------------------------------------------------- buying

local function shake(object: GuiObject)
	local home = object:GetAttribute("Home") :: UDim2? or object.Position
	object:SetAttribute("Home", home)
	task.spawn(function()
		local began = os.clock()
		while os.clock() - began < 0.4 do
			local u = (os.clock() - began) / 0.4
			object.Position = home :: UDim2 + UDim2.fromOffset(math.sin(u * 19) * 9 * unit * (1 - u), 0)
			RunService.PreRender:Wait()
		end
		object.Position = home :: UDim2
	end)
end

-- Writes on a buy button. With a price in Stars the coin stands next to it, otherwise the text has the button to itself.
local function write(button: any, text: string, coin: boolean, grey: boolean?)
	local label, picture = button.Top.Label, button.Top:FindFirstChild("Coin")
	if picture then
		local home, size = label:GetAttribute("Home") or label.Position, label:GetAttribute("Size") or label.Size
		label:SetAttribute("Home", home)
		label:SetAttribute("Size", size)
		label.Position, label.Size = if coin then home else UDim2.fromScale(0.08, 0.2), if coin then size else UDim2.fromScale(0.84, 0.48)
		label.TextXAlignment = if coin then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
		picture.Visible = coin
	end
	label.Text = text
	button.Top.Face.BackgroundColor3 = if grey then GREY else PLAIN
end

local function dressAll()
	for _, dress in dressers do dress() end
end

-- Keeps a button's text right (dress: text, whether it is a price in Stars, grey) and says what it does. Returns what makes it wobble.
local function setBuy(button: any, dress: () -> (string, boolean, boolean?), pressed: () -> ()): (number) -> ()
	table.insert(dressers, function() if buying ~= button then write(button, dress()) end end)
	return buttonFx(button, function() task.spawn(pressed) end)
end

local function sparkle(button: any, top: any)
	local spot = (button.AbsolutePosition + button.AbsoluteSize / 2 - top.frame.AbsolutePosition) / unit
	ShopArt.spray(top, spot.X, spot.Y, 24, "star", STARS, 140, 420, 0, 6.3, 300)
end

-- Pays with Stars: ask sends the request, has says whether it worked. Returns true once it did.
local function payStars(price: number, button: any, top: any, ask: () -> (), has: () -> boolean): boolean
	if buying then return false end
	if stars() < price then
		if button.Top.Label.Text == GET_STARS then
			jump("Stars")
			return false
		end
		UiSounds.play("TooFew")
		shake(button)
		shake(bar.Money)
		ShopController.say(`You need {commas(price - stars())} more Stars`)
		if mayBuyRandom() then -- for a moment the button leads to more
			write(button, GET_STARS, false)
			task.delay(GET_TIME, dressAll)
		end
		return false
	end
	buying, refused = button, false
	local asked = os.clock()
	ask()
	while not has() and not refused and os.clock() - asked < Shop.AnswerWait do task.wait() end
	local worked = has()
	if not worked then
		if not refused then ShopController.say("That didn't work. Try again") end
	elseif isOpen then
		UiSounds.play("Buy")
		write(button, "Yours!", false)
		sparkle(button, top)
		task.wait(1.3)
	end
	buying = nil
	dressAll()
	return worked
end

-- The picture of a case flies from one place to another over all menus. at: its middle.
local function carry(image: string, at: Vector2, size: number, to: () -> (Vector2, number), done: () -> ())
	local picture = Instance.new("ImageLabel")
	picture.BackgroundTransparency, picture.Image, picture.AnchorPoint = 1, image, Vector2.new(0.5, 0.5)
	Juice.board(picture)
	local spot = at - (picture.Parent :: any).AbsolutePosition
	picture.Position, picture.Size = UDim2.fromOffset(spot.X, spot.Y), UDim2.fromOffset(size, size)
	Juice.play(picture, Motion.FlyTime, function(u: number)
		local v = u * u * (3 - 2 * u)
		local goal, tall = to()
		local grow, way = 1 + (tall / size - 1) * v, (goal - at) * v
		return way.X, way.Y - math.sin(u * math.pi) * Motion.FlyHigh * unit, grow, grow, math.sin(u * math.pi * 2) * Motion.FlyTurn
	end, 0, function()
		done()
		if picture.Parent == nil then return end
		local goal, tall = to() -- Juice has just put it back where it began
		picture.Position, picture.Size = UDim2.fromOffset(goal.X - (at - spot).X, goal.Y - (at - spot).Y), UDim2.fromOffset(tall, tall)
		local fade = TweenService:Create(picture, QUICK, { ImageTransparency = 1 })
		fade.Completed:Once(function() picture:Destroy() end)
		fade:Play()
	end)
end

-- The Cases menu at one case, which flies there. Closing that comes back to the same place in the shop, and so does the case.
local function lookInto(caseId: string, prize: any)
	local at, back = page.CanvasPosition, whenClosed
	local case = prize.frame.Case
	local function here(): (Vector2, number) return case.AbsolutePosition + case.AbsoluteSize / 2, case.AbsoluteSize.Y end
	local from, size = here()
	local there, tall = Vector2.zero, 0
	ShopController.setOpen(false)
	CaseController.openMenu(caseId, function()
		ShopController.setOpen(true, nil, nil, back)
		if not isOpen then return end
		page.CanvasPosition = at
		for _, card in cards do settle(card) end
		prize.frame.Visible = false
		carry(case.Image, there, tall, here, function() prize.frame.Visible = true end)
	end, if GuiService.ReducedMotionEnabled then nil else Motion.FlyTime)
	local preview = (player.PlayerGui :: any).Cases.Browse.Canvas.Preview
	there, tall = preview.AbsolutePosition + preview.AbsoluteSize / 2, preview.AbsoluteSize.Y * Motion.FlySize -- now: in a moment the menu falls in
	carry(case.Image, from, size, function() return there, tall end, function() end)
end

local function setCase(button: any, caseId: string, top: any, prize: any): (number) -> ()
	local robux = button:GetAttribute("Pay") == "Robux"
	local price = Products.items[caseId].stars
	return setBuy(button, function()
		if not robux then return commas(price), true end
		return if mayBuyRandom() then RobuxPrice.text(caseId) else "View", false
	end, function()
		if robux then
			lookInto(caseId, prize)
			return
		end
		local before = CaseMenu.owned(caseId)
		payStars(price, button, top, function() Remotes.get("BuyCase"):FireServer(caseId) end, function()
			local now = CaseMenu.owned(caseId)
			if now <= before then return false end
			BuyMoment.play(caseId)
			ShopController.say(`You own {commas(now)} {Cases.Cases[caseId].DisplayName} {if now == 1 then "Case" else "Cases"}`)
			return true
		end)
	end)
end

-- Something that is owned once and then worn: a death or an outfit. If it only costs Robux the whole card (Open) buys it.
local function setOnce(frame: any, id: string, top: any): (number) -> ()
	local button = frame.Buy
	local price, tab = Products.items[id].stars, Products.items[id].tab
	local function owned(): boolean return Owned.get(player, tab, id) == true end
	local function worn(): boolean return player:GetAttribute("Equipped" .. tab) == id end
	if price == nil then frame.Open.Activated:Connect(function() if not owned() then Remotes.get("BuyItem"):FireServer(id) end end) end
	return setBuy(button, function()
		if owned() then return if worn() then "Equipped" else "Equip", false, worn() end
		return if price then commas(price) else RobuxPrice.text(id), price ~= nil
	end, function()
		if owned() then
			if not worn() then Remotes.get("Equip"):FireServer(tab, id) end
		elseif price then
			payStars(price, button, top, function() Remotes.get("BuyItem"):FireServer(id) end, owned)
		else
			Remotes.get("BuyItem"):FireServer(id)
		end
	end)
end

-- A pack: bought once, everything in it is owned for good. Its card buys it too; its second button, and its card once it is owned, open it for a close look.
local function setPack(frame: any, id: string): (number) -> ()
	local function look()
		ShopController.setOpen(false)
		LoadoutController.openPack(id, frame:GetAttribute("DisplayName"), function() ShopController.setOpen(true, frame:GetAttribute("Section")) end)
	end
	local function owned(): boolean
		for _, gift in Products.items[id].gives do if Owned.get(player, gift[1], gift[2]) ~= true then return false end end
		return true
	end
	if frame:FindFirstChild("Inspect") then buttonFx(frame.Inspect, look) end
	local function press()
		if owned() then look() else Remotes.get("BuyItem"):FireServer(id) end
	end
	frame.Open.Activated:Connect(press)
	return setBuy(frame.Buy, function()
		if owned() then return "Owned", false, true end
		return RobuxPrice.text(id), false
	end, press)
end

-- A pass: bought once, by its button or its whole card.
local function setPass(frame: any, id: string): (number) -> ()
	local function owned(): boolean return player:GetAttribute(id) == true end
	local function press() if not owned() then Remotes.get("BuyItem"):FireServer(id) end end
	frame.Open.Activated:Connect(press)
	return setBuy(frame.Buy, function()
		if owned() then return "Owned", false, true end
		return RobuxPrice.text(id), false
	end, press)
end

-- The server's answer to BuyItem, or something bought earlier or outside the game that arrives now.
local function onBought(id: string, problem: string?, test: boolean?)
	if problem then
		refused = true
		ShopController.say(PROBLEMS[problem] or "That didn't work. Try again")
		return
	end
	robuxWindow()
	UiSounds.play("Buy")
	local item, place = Products.items[id], places[id]
	if item.kind ~= "Stars" then BuyMoment.play(id) end
	local what = if item.tab then `{page.List[id .. "Front"].ItemName.Text} is yours` elseif item.kind == "Pack" then "The gun and the elimination are yours" elseif item.kind == "Pass" then `{page.List[id]:GetAttribute("DisplayName")} is yours` elseif item.kind == "Stars" then `You got {commas(item.count)} Stars` else `You got {item.count} {Cases.Cases[item.case].DisplayName} {if item.count == 1 then "Case" else "Cases"}`
	ShopController.say(what .. (if test then " (test, no Robux paid)" else "!"))
	if isOpen and place and buying == nil then
		buying = place.button
		write(place.button, "Yours!", false)
		sparkle(place.button, place.top)
		task.wait(1.3)
		buying = nil
		dressAll()
	end
end

---------------------------------------------------------------- every frame

local function setPrice(amount: number)
	starsShown = amount
	bar.Money.Label.Text = commas(math.round(amount))
end

-- For a controller: the first buy button of the section on screen. Roblox scrolls to what is selected, so it must not be one elsewhere.
local function firstBuy(): any
	local first: any = nil
	for _, card in cards do
		if card.buy == nil or card.frame:GetAttribute("Section") ~= section then continue end
		if first == nil or card.home.Y.Scale < first.home.Y.Scale - 0.001 or (card.home.Y.Scale < first.home.Y.Scale + 0.001 and card.home.X.Scale < first.home.X.Scale) then first = card end
	end
	return if first then first.buy else cards[1].buy
end

local function render(dt: number)
	if not isOpen then return end
	if not inLobby() then -- a match began
		ShopController.setOpen(false)
		return
	end
	time += dt
	for _, name in HIDE do
		local other = player.PlayerGui:FindFirstChild(name)
		if other and other:IsA("ScreenGui") and other.Enabled then
			other.Enabled = false
			if not table.find(hidden, other) then table.insert(hidden, other) end
		end
	end
	UserInputService.MouseBehavior, UserInputService.MouseIconEnabled = Enum.MouseBehavior.Default, true
	if GuiService.SelectedObject == nil and scrolling == nil and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = firstBuy() end
	followScroll()
	local arrived = StarsMoment.stars()
	if starsShown ~= arrived then setPrice(if math.abs(arrived - starsShown) < 2 then arrived else starsShown + (arrived - starsShown) * (1 - math.exp(-12 * dt))) end

	local calm = GuiService.ReducedMotionEnabled
	local function shine(button: any, wait: number) -- a glint over the price buttons now and then
		button.Top.Face.Shine.UIGradient.Offset = Vector2.new(math.clamp(((time - wait) % Motion.ShineEvery) / 0.45 - 1, -1, 1), 0)
	end
	local mouse = UserInputService:GetMouseLocation() - GuiService:GetGuiInset() - menu.AbsolutePosition
	local top, bottom = page.AbsolutePosition.Y, page.AbsolutePosition.Y + page.AbsoluteSize.Y
	for _, stage in stages do stage.on = false end
	local selected, near = GuiService.SelectedObject, nil :: any -- the card under the mouse, or with the selected button
	if not calm then
		for _, card in cards do
			local p, s = card.frame.AbsolutePosition, card.frame.AbsoluteSize
			if selected then
				if selected:IsDescendantOf(card.frame) or (card.front and selected:IsDescendantOf(card.front)) then near = card end
			elseif UserInputService.MouseEnabled and mouse.Y > top and mouse.X > p.X and mouse.X < p.X + s.X and mouse.Y > p.Y and mouse.Y < p.Y + s.Y then
				near = card
			end
		end
	end
	room = room:Lerp(if near then dark:Lerp(near.glow, Motion.Room) else dark, 1 - math.exp(-6 * dt))
	menu.Shade.BackgroundColor3 = room
	for i, card in cards do
		local frame = card.frame
		local position, size = frame.AbsolutePosition, frame.AbsoluteSize
		local y = top - page.CanvasPosition.Y + card.home.Y.Scale * page.List.AbsoluteSize.Y -- where it belongs, also while it is still arriving
		local on = y < bottom and y + size.Y / frame.UIScale.Scale > top -- its full size: it may still be small
		if on and card.waiting then
			card.waiting = false
			local wait = if calm then 0 else (frame:GetAttribute("Column") or 0) * 0.07
			local info = TweenInfo.new(ENTER.Time, ENTER.EasingStyle, ENTER.EasingDirection, 0, false, wait)
			TweenService:Create(frame, info, { Position = card.home }):Play()
			TweenService:Create(frame.UIScale, info, { Scale = 1 }):Play()
			card.settled = time + ENTER.Time + wait + 0.05
		end
		stepHover(card, near == card, dt)
		card.dim += ((if near and near ~= card then 1 else 0) - card.dim) * (1 - math.exp(-10 * dt))
		card.shade.BackgroundTransparency = 1 - Motion.Dim * card.dim
		if card.front then
			card.front.Position, card.front.UIScale.Scale = frame.Position, frame.UIScale.Scale
			if y + size.Y * 0.18 < bottom and y + size.Y * 0.87 > top then card.stage.on = true end -- not when only its rim shows
		end
		if card.film then
			(if on then ShopDeaths.play else ShopDeaths.stop)(card.film)
			card.film.leap = card.hover
			ShopDeaths.step(card.film, dt)
		elseif card.pack then
			(if on then ShopPack.play else ShopPack.stop)(card.pack)
			ShopPack.step(card.pack, dt)
		elseif card.wearer then
			(if on then ShopOutfits.play else ShopOutfits.stop)(card.wearer)
			card.wearer.leap = card.hover
			ShopOutfits.step(card.wearer, dt, calm)
		end
		ShopArt.stepTop(card.top, dt)
		if not on then continue end
		local lean = (mouse - position - size / 2) / size * 2
		lean = if calm or math.abs(lean.X) > 1 or math.abs(lean.Y) > 1 or not UserInputService.MouseEnabled then Vector2.zero else lean
		card.lean = card.lean:Lerp(lean, 1 - math.exp(-8 * dt))
		local t = if calm then 0 else time + i
		if card.scene then ShopArt.stepScene(card.scene, if calm then 0 else dt, t, card.lean) end
		if card.prize then ShopArt.stepPrize(card.prize, time, card.lean, not calm, card.hover) end
		if card.perks then card.perks.UIScale.Scale = 1 + Motion.PerkGrow * card.hover end
		shine(card.buy, i * 0.25)
		if card.stars then shine(card.stars, i * 0.25 + Motion.ShineNext) end
	end
	for _, stage in stages do stage.frame.Visible = stage.on end
end

---------------------------------------------------------------- open and close

-- The card someone was sent to: in the middle of the screen, and it swells when it has arrived.
local function pointAt(id: string)
	for _, card in cards do
		if card.frame.Name ~= id then continue end
		local tall = page.List.AbsoluteSize.Y
		local middle = (card.home.Y.Scale + card.frame.Size.Y.Scale / 2) * tall
		page.CanvasPosition = Vector2.new(0, math.clamp(middle - page.AbsoluteWindowSize.Y / 2, 0, math.max(page.AbsoluteCanvasSize.Y - page.AbsoluteWindowSize.Y, 0)))
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = card.buy end
		if GuiService.ReducedMotionEnabled then return end
		card.point = time + ENTER.Time + (card.frame:GetAttribute("Column") or 0) * 0.07 + 0.1
		return
	end
end

-- at: the section to start in; id: the card to start at. closed: runs once when the player closes the shop.
function ShopController.setOpen(open: boolean, at: string?, id: string?, closed: (() -> ())?)
	if open == isOpen or gui == nil then return end
	if at == "Stars" and not mayBuyRandom() then at = nil end
	isOpen, whenClosed = open, closed
	menuInput.Enabled, menu.Visible = open, open
	GuiService.TouchControlsEnabled = not open
	GuiService.SelectedObject = nil
	blur.Enabled = open
	if open then
		fit()
		page.CanvasPosition = Vector2.zero
		setPrice(stars())
		time = 0
		for i, card in cards do
			local from = ARRIVE[card.frame.Name] or ARRIVE.Hero
			settle(card)
			card.waiting = true
			local far = if GuiService.ReducedMotionEnabled then 0 else 1
			card.frame.Position = card.home + UDim2.fromScale(from[1] / WIDE * far, from[2] / page:GetAttribute("Tall") * far)
			card.frame.UIScale.Scale = 1 + (from[3] - 1) * far
			if card.prize then ShopArt.resetPrize(card.prize, 1.2 + i % 5 * 0.8) end
		end
		mark(at or "Featured")
		if at then page.CanvasPosition = Vector2.new(0, sectionTop(at)) end
		if id then pointAt(id) end
	else
		if scrolling then scrolling:Cancel() end
		scrolling = nil
		ShopArt.stop(tops)
		for _, card in cards do
			if card.film then ShopDeaths.stop(card.film) end
			if card.pack then ShopPack.stop(card.pack) end
			if card.over then stepHover(card, false, 0) end
		end
		for _, other in hidden do other.Enabled = true end
		table.clear(hidden)
	end
end

local function leave()
	local back = whenClosed
	ShopController.setOpen(false)
	if back then back() end
end

local function buildInput()
	local K = Enum.KeyCode
	menuInput = Instance.new("InputContext")
	menuInput.Name, menuInput.Priority, menuInput.Sink, menuInput.Enabled = "ShopMenu", 5050, true, false
	local function action(name: string, keys: { Enum.KeyCode }, pressed: (() -> ())?)
		local new = Instance.new("InputAction")
		new.Name, new.Type = name, Enum.InputActionType.Bool
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode, binding.Parent = key, new
		end
		new.Parent = menuInput
		if pressed then new.Pressed:Connect(pressed) end
	end
	-- While the shop is open this swallows the gameplay keys and the other menus' keys.
	action("Block", { K.W, K.A, K.S, K.D, K.Up, K.Down, K.Space, K.LeftControl, K.LeftShift, K.Left, K.Right, K.Q, K.E, K.C, K.L, K.J, K.N, K.V, K.MouseLeftButton, K.ButtonR2, K.ButtonL2 })
	action("Close", { K.ButtonB, K.K }, function() leave() end)
	action("SectionBack", { K.ButtonL1 }, function() step(-1) end)
	action("SectionNext", { K.ButtonR1 }, function() step(1) end)
	menuInput.Parent = ReplicatedStorage
end

function ShopController.start()
	local screen: any = player:WaitForChild("PlayerGui"):WaitForChild("Shop")
	menu = screen:WaitForChild("Menu")
	page, bar = menu:WaitForChild("Page"), menu:WaitForChild("Bar")
	page:WaitForChild("List"):WaitForChild("VIP")
	dark = menu.Shade.BackgroundColor3
	ShopArt.build(screen)
	BuyMoment.picture = LoadoutController.picture
	blur = Instance.new("BlurEffect")
	blur.Name, blur.Size, blur.Enabled, blur.Parent = "ShopBlur", BLUR, false, Lighting
	buildInput()

	local films, outfits = 0, 0
	local own: { [string]: { any } } = {}
	for _, frame in page.List:GetChildren() do
		local kind, at = frame:GetAttribute("Kind"), frame:GetAttribute("Section")
		if kind ~= "Outfit" and kind ~= "Death" then continue end
		own[at] = own[at] or {}
		table.insert(own[at], frame)
	end
	for at, frames in own do stages[at] = ShopStage.new(frames) end
	for _, frame in page.List:GetChildren() do
		if frame:GetAttribute("Section") == nil then continue end
		local top = ShopArt.top(frame.Top)
		local card: any = { frame = frame, home = frame.Position, top = top, lean = Vector2.zero, waiting = false, over = false, hover = 0, speed = 0, settled = 0, dim = 0, kickAt = 0, kicks = {} }
		table.insert(tops, top)
		table.insert(cards, card)
		card.scene, card.buy = ShopArt.scene(frame.Scene), frame.Buy
		card.glow = frame.Scene.Halo.ImageColor3
		card.sparks = { PLAIN, card.glow, card.glow:Lerp(PLAIN, 0.5) }
		local kind, id = frame:GetAttribute("Kind"), frame:GetAttribute("Item") or frame.Name -- Item: in Featured, where something from below is shown again
		if id == frame.Name then places[id] = { button = frame.Buy, top = top } end
		if frame:FindFirstChild("Prize") then card.prize = ShopArt.prize(frame.Prize, top, 1) end
		if kind == "Case" then
			card.stars = frame.BuyStars
			for _, button in { card.buy, card.stars } do table.insert(card.kicks, setCase(button, id, top, card.prize)) end
			frame.Open.Activated:Connect(function() lookInto(id, card.prize) end) -- the whole card
		elseif kind == "Pack" then
			if frame:FindFirstChild("Film") then
				card.pack = ShopPack.film(frame.Film, function()
					ShopArt.spray(top, top.w * 0.82, top.h * 0.54, 22, "dust", GOO, 80, 420, 0, 6.3, 420)
				end)
			end
			card.kicks = { setPack(frame, id) }
		elseif kind == "Pass" then
			card.perks = frame.Perks
			card.kicks = { setPass(frame, id) }
		elseif kind == "Stars" then
			frame.Amount.Label.Text = commas(Shop.Stars[id].Stars)
			local function press()
				StarsMoment.from(frame)
				Remotes.get("BuyItem"):FireServer(id)
			end
			card.kicks = { setBuy(frame.Buy, function() return RobuxPrice.text(id), false end, press) }
			frame.Open.Activated:Connect(press) -- the whole card
		elseif kind == "Outfit" then
			outfits += 1
			local teams, middle = frame.Teams, frame.Film.Position.X.Scale + frame.Film.Size.X.Scale / 2
			card.wearer = ShopOutfits.film(stages[frame:GetAttribute("Section")], frame.Film, id, outfits, function(what: string)
				local b = BEATS[what]
				ShopArt.spray(top, top.w * (if what == "steam" then middle - 0.1 else middle), top.h * b[9], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], if what == "shot" then 0.14 else nil)
			end, function(side: number)
				for i, team in { teams.Cowboys, teams.Sheriffs } do
					TweenService:Create(team, QUICK, { ImageTransparency = if i == side then 0 else 0.55 }):Play()
					TweenService:Create(team.UIScale, QUICK, { Scale = if i == side then 1.15 else 0.8 }):Play()
				end
			end)
			card.kicks = { setOnce(frame, id, top) }
		else
			films += 1
			card.film = ShopDeaths.film(stages.Deaths, frame.Film, id, films, function()
				ShopArt.spray(top, top.w * 0.55, top.h - 178, 9, "dust", SAND, 40, 190, -2.9, -0.24, 260)
			end)
			card.kicks = { setOnce(frame, id, top) }
		end
		if frame:FindFirstChild("Rarity") then
			local assets = (ReplicatedStorage :: any).Assets
			local rarity = (if kind == "Outfit" then assets.Outfits else assets.Effects.DeathEffects)[id]:GetAttribute("Rarity") or "Common"
			local plate = frame.Rarity
			plate.Label.Text = rarity
			Metal.dress(plate.Label, rarity, true)
			for _, part in { plate.Left.Stone, plate.Right.Stone } do part.UIGradient.Color = CaseCards.gradient(rarity) end
		end
		if card.film or card.wearer then card.stage, card.front = stages[frame:GetAttribute("Section")], ShopStage.split(frame) end
		card.shade = Instance.new("Frame") -- dark while another card is looked at; under the rarity's plate
		card.shade.Name, card.shade.BackgroundColor3, card.shade.BackgroundTransparency, card.shade.BorderSizePixel = "Dim", Color3.new(), 1, 0
		card.shade.Size, card.shade.ZIndex = UDim2.fromScale(1, 1), 9
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(0, 22), card.shade
		card.shade.Parent = card.front or frame
	end
	dressAll()
	RobuxPrice.changed:Connect(dressAll)
	player.AttributeChanged:Connect(function(name: string)
		if name == "PaidRandom" then fit() end
		if name == "PaidRandom" or name == "EquippedEliminations" or name == "EquippedCharacters" or name == "VIP" or name == "OwnedVersion" then dressAll() end
	end)
	Remotes.get("Bought").OnClientEvent:Connect(onBought)

	bar.Money.More:SetAttribute("OwnSound", true)
	buttonFx(bar.Money.More, function() jump("Stars") end)
	buttonFx(bar.Close, leave)
	for _, name in SECTIONS do
		local tab = bar.Tabs[name]
		tab:SetAttribute("OwnSound", true)
		tab.Activated:Connect(function() jump(name) end)
		tab.MouseEnter:Connect(function() TweenService:Create(tab.Icon.UIScale, QUICK, { Scale = 1.16 }):Play() end)
		tab.MouseLeave:Connect(function() TweenService:Create(tab.Icon.UIScale, QUICK, { Scale = if section == name then 1.08 else 1 }):Play() end)
	end
	page.InputBegan:Connect(function(input: InputObject) -- the player's own scrolling wins
		if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and scrolling then
			scrolling:Cancel()
			scrolling = nil
		end
	end)
	menu:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fit)
	gui = screen
	fit()
	RunService:BindToRenderStep("Shop", Enum.RenderPriority.Camera.Value + 3, render)
	local more = {}
	for _, attribute in { "Sprites", "Swirl" } do
		local image = Instance.new("ImageLabel")
		image.Image = screen:GetAttribute(attribute)
		table.insert(more, image)
	end
	table.insert(more, screen)
	Downloads.later(Downloads.MENUS, more)
end

return ShopController
