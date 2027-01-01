--!strict
-- What happens when a purchase went through: "Yours!", "Sold!" or a crate that blows open, taking turns (Config/UiMotion).
-- Drives the hand-built StarterGui.BuyMoment. Only shows it: the server has already given the item. A click skips to the end.
-- Stars have their own (Ui/StarsMoment).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any
local Cases = require(Shared.Config:WaitForChild("Cases") :: ModuleScript) :: any
local Products = require(Shared:WaitForChild("Products") :: ModuleScript) :: any
local Juice = require(script.Parent:WaitForChild("Juice") :: ModuleScript) :: any
local Metal = require(script.Parent:WaitForChild("Metal") :: ModuleScript) :: any
local inLobby = require(script.Parent:WaitForChild("InLobby") :: ModuleScript) :: any

local WAYS = { "Yours", "Sold", "Crate" }
local W, H = 1600, 900 -- the screen it was drawn on
local LETTERS = "YOURS!"
local LEAVE = 0.28 -- seconds it takes to go

local BuyMoment = {}
BuyMoment.picture = nil :: any -- LoadoutController.picture; set by ShopController (it would need this module, and this it)

local player = Players.LocalPlayer
local random = Random.new()
local gui: any, canvas: any
local homes: { [any]: { at: UDim2, size: UDim2, turn: number } } = {}
local letters: { any } = {}
local words: { [any]: number } = {} -- big text -> its height, of what it is in. TextScaled stops at 100 pixels, a UIScale doesn't
local playing: RBXScriptConnection? = nil
local current, startedAt = "", -math.huge
local skipTo: (() -> ())? = nil

local function clamp01(x: number): number return math.clamp(x, 0, 1) end
local function out(u: number): number return 1 - (1 - clamp01(u)) ^ 3 end
local function over(u: number): number
	u = clamp01(u) - 1
	return 1 + 2.7 * u ^ 3 + 1.7 * u ^ 2
end

-- x, y: moved from its place, in pixels of the drawing.
local function put(object: any, x: number, y: number, size: number, turn: number?)
	local home = homes[object]
	size = math.max(size, 0.001)
	object.Position = home.at + UDim2.fromScale(x / object:GetAttribute("OfWide"), y / object:GetAttribute("OfTall"))
	if words[object] then
		object.UIScale.Scale = math.max(object.Parent.AbsoluteSize.Y * words[object] * size / object.TextSize, 0.001)
	else
		object.Size = UDim2.fromScale(home.size.X.Scale * size, home.size.Y.Scale * size)
	end
	object.Rotation = home.turn + (turn or 0)
end

local function remember(object: any, wide: number, tall: number) -- wide, tall: of what it is in
	homes[object] = { at = object.Position, size = object.Size, turn = object.Rotation }
	object:SetAttribute("OfWide", wide)
	object:SetAttribute("OfTall", tall)
end

-- Whole and from the front, in the middle of its picture.
local function frameFigure(view: ViewportFrame)
	local model, camera = view:FindFirstChildWhichIsA("Model"), view.CurrentCamera
	if model == nil or camera == nil then return end
	local middle, size = model:GetBoundingBox()
	local shape = 340 / 420 -- of the figure; its AbsoluteSize isn't known before it is shown
	local tall = math.max(size.Y, math.max(size.X, size.Z) / shape) * 1.12
	local away = tall / 2 / math.tan(math.rad(camera.FieldOfView / 2)) + size.Z / 2
	camera.CFrame = CFrame.lookAt(middle.Position + Vector3.new(-0.3, 0.12, -1).Unit * away, middle.Position)
end

BuyMoment.frameFigure = frameFigure

local function stop()
	if playing then playing:Disconnect() end
	playing, skipTo = nil, nil
	gui.Enabled = false
	gui.Canvas.Figure.Viewport:ClearAllChildren()
	if GuiService.SelectedObject == gui.Shade then GuiService.SelectedObject = nil end
end

-- What is shown for something the shop sells: fills in the card and the figure. Returns its name.
local function fill(id: string): string
	local item, assets, shop = Products.items[id], (ReplicatedStorage :: any).Assets, (player :: any).PlayerGui.Shop.Menu.Page.List
	local figure, card = canvas.Figure, canvas.Card
	local shopCard = shop:FindFirstChild(id)
	local land = shopCard and shopCard:FindFirstChild("Scene") and shopCard.Scene:FindFirstChild("Land")
	card.Land.Image = if land then land.Image else ""
	card.Sky:ClearAllChildren()
	if land then -- the sky behind it is the scene's own colour
		card.Sky.BackgroundColor3 = land.Parent.BackgroundColor3
		for _, kind in { "UIGradient", "UICorner" } do
			local own = land.Parent:FindFirstChildWhichIsA(kind)
			if own then own:Clone().Parent = card.Sky end
		end
	end
	figure.Count.Visible = item.case ~= nil and item.count > 1
	figure.Count.Text = "×" .. item.count
	local name, rarity = id, "Gold"
	if item.case then
		figure.Icon.Image, figure.Icon.Visible, figure.Viewport.Visible = assets.Cases[Cases.Cases[item.case].Model]:GetAttribute("Icon"), true, false
		name = Cases.Cases[item.case].DisplayName .. (if item.count > 1 then " Cases" else " Case")
	elseif item.pass then
		figure.Icon.Image, figure.Icon.Visible, figure.Viewport.Visible = shopCard.Prize.Case.Image, true, false
		name = shopCard:GetAttribute("DisplayName")
	else
		local tab, itemName = item.tab, id
		if item.gives then tab, itemName = item.gives[1][1], item.gives[1][2] end
		local model = (if tab == "Revolvers" then assets.Revolvers elseif tab == "Characters" then assets.Outfits else assets.Effects.DeathEffects)[itemName]
		BuyMoment.picture(figure, model)
		if figure.Viewport.Visible then frameFigure(figure.Viewport) end
		name, rarity = model:GetAttribute("DisplayName") or itemName, model:GetAttribute("Rarity") or "Gold"
	end
	if item.gives and shopCard then name = shopCard:GetAttribute("DisplayName") or name end
	card.Label.Text, canvas.ItemName.Text = name, name
	Metal.dress(canvas.ItemName, rarity, true)
	-- What is left after "Sold!": the thing itself, small.
	local target = canvas.Target
	local old = target:FindFirstChild("Viewport")
	if old then old:Destroy() end
	target.Image = if figure.Icon.Visible then figure.Icon.Image else ""
	if figure.Viewport.Visible then
		local view = figure.Viewport:Clone()
		view.CurrentCamera, view.Parent = view:FindFirstChildWhichIsA("Camera"), target
	end
	return name
end

---------------------------------------------------------------- the three ways. Each returns how long it lasts and what draws it.

type Way = () -> (number, (t: number, once: (string) -> boolean) -> ())

local function centre(object: any): (number, number)
	return object.AbsolutePosition.X + object.AbsoluteSize.X / 2, object.AbsolutePosition.Y + object.AbsoluteSize.Y / 2
end

local function show(...: any)
	for _, object in { canvas.Card, canvas.Figure, canvas.Word, canvas.Sign, canvas.Crate, canvas.Target, canvas.Glow } do object.Visible = false end
	for _, object in { ... } do object.Visible = true end
end

local function flash(t: number, bright: number)
	gui.Flash.BackgroundTransparency = if t < 0 then 1 else 1 - bright * (1 - clamp01(t / 0.3))
end

local ways: { [string]: Way } = {}

-- The card charges up and bursts, what was bought jumps out of it, and the word slams in letter by letter.
ways.Yours = function()
	local BURST = 0.95
	show(canvas.Card, canvas.Figure, canvas.Glow)
	return 3, function(t, once)
		local charge = clamp01((t - 0.25) / (BURST - 0.25))
		if t < BURST then
			local size = over(t / 0.28) * (1 + 0.14 * charge ^ 2)
			local shake = 9 * charge ^ 2
			local x, y, turn = random:NextNumber(-shake, shake), random:NextNumber(-shake, shake), math.sin(t * 46) * 2.6 * charge
			put(canvas.Card, x, y, size, turn)
			put(canvas.Figure, x, y + 18, size * 0.86, turn)
			put(canvas.Glow, 0, 0, 0.3 + 0.9 * charge)
			return
		end
		local since = t - BURST
		if once("burst") then
			canvas.Card.Visible, canvas.Word.Visible = false, true
			local x, y = centre(canvas.Card)
			Juice.burstAt(x, y, 34)
			Juice.shardsAt(canvas.Card, Color3.fromHex("c98850"), 16)
		end
		flash(since, 0.45)
		put(canvas.Figure, 0, -40, 0.5 + 0.62 * over(since / 0.42), 8 * (1 - out(since / 0.4)))
		put(canvas.Glow, 0, -20, 1.2 + 0.08 * math.sin(t * 5), t * 20)
		for i, letter in letters do
			local u = (since - 0.16 - (i - 1) * 0.075) / 0.15
			letter.Visible = u > 0
			if u > 0 then
				local after = math.max(u - 1, 0) * 0.15
				put(letter, 0, 0, (if u < 1 then 2.6 - 1.6 * u * u else 1 + 0.14 * math.exp(-9 * after) * math.cos(after * 40)), if u < 1 then -14 * (1 - u) else 0)
			end
		end
		put(canvas.ItemName, 0, 118, over((since - 0.72) / 0.25))
	end
end

-- A sign is slammed onto the card, and the card shoots down and leaves what was bought.
ways.Sold = function()
	local SLAM, GO = 0.5, 1.55
	show(canvas.Card, canvas.Figure, canvas.Sign)
	canvas.Target.New.Visible = false
	return 3, function(t, once)
		local jolt = if t > SLAM then 16 * math.exp(-11 * (t - SLAM)) * math.cos((t - SLAM) * 48) else 0
		local fly = clamp01((t - GO - 0.16) / 0.3)
		local wind = if t > GO then math.sin(clamp01((t - GO) / 0.16) * math.pi) * 0.09 else 0
		local way = fly * fly
		local x, y = 0, 0.43 * H * way + jolt - 60 * math.sin(fly * math.pi)
		local size = over(t / 0.28) * (1 + wind) * (1 - 0.88 * way)
		put(canvas.Card, x, y, size, 20 * way)
		put(canvas.Figure, x, y + 18 * size, size * 0.86, 20 * way)
		local down = clamp01((t - SLAM + 0.15) / 0.15)
		canvas.Sign.Visible = down > 0 and fly < 1
		put(canvas.Sign.Label, 0, 0, 1)
		put(canvas.Sign, x, y, (if down < 1 then 3 - 2 * down * down else 1) * (1 + wind) * (1 - 0.88 * way), -8 + 20 * way + (if down < 1 then -12 * (1 - down) else 0))
		if t > SLAM and once("slam") then
			Juice.dust(canvas.Sign)
			Juice.shardsAt(canvas.Sign, Color3.fromHex("e4a35c"), 14)
		end
		local landed = t - GO - 0.46
		if landed > 0 then
			put(canvas.Target, 0, 0, 1.5 * (1 + 0.35 * math.exp(-7 * landed) * math.cos(landed * 26)))
			if once("land") then
				canvas.Card.Visible, canvas.Figure.Visible, canvas.Target.Visible, canvas.Target.New.Visible = false, false, true, true
				Juice.stars(canvas.Target)
			end
			put(canvas.Target.New, 0, 0, over(landed / 0.25), -6)
			put(canvas.ItemName, 0, -230, over((landed - 0.08) / 0.28))
		end
	end
end

-- It is nailed into a crate that jumps, jumps higher, and blows apart.
ways.Crate = function()
	local FIRST, STEP, BLOW = 0.3, 0.09, 2.15
	show(canvas.Card, canvas.Figure, canvas.Crate)
	local planks = {}
	for i = 1, 6 do
		local side = if i % 2 == 0 then 1 else -1
		planks[i] = { object = canvas.Crate["Plank" .. i], side = side, vx = side * random:NextNumber(500, 1000), vy = random:NextNumber(-1150, -550) + i * 60, spin = side * random:NextNumber(200, 520) }
	end
	return 3.7, function(t, once)
		-- two jumps, with a little wait between them
		local a, b = clamp01((t - 1.2) / 0.28), clamp01((t - 1.62) / 0.42)
		local y = -46 * 4 * a * (1 - a) - 120 * 4 * b * (1 - b)
		local turn = 4 * math.sin(a * math.pi) - 7 * math.sin(b * math.pi)
		if a == 1 and once("one") then Juice.dust(canvas.Crate) end
		if b == 1 and once("two") then Juice.dust(canvas.Crate) end
		if t < BLOW then
			local size = over(t / 0.26)
			put(canvas.Card, 0, y, size, turn)
			put(canvas.Figure, 0, y + 18, size * 0.86, turn)
			put(canvas.Crate, 0, y, 1, turn)
			for i, plank in planks do
				local u = clamp01((t - FIRST - (i - 1) * STEP) / 0.13)
				plank.object.Visible = u > 0
				put(plank.object, plank.side * 900 * (1 - u) ^ 1.5, -120 * (1 - u), 1, plank.side * -28 * (1 - u))
			end
			local stamp = clamp01((t - 0.98) / 0.13)
			canvas.Crate.Fragile.Visible = stamp > 0
			put(canvas.Crate.Fragile, 0, 0, 2.4 - 1.4 * stamp * stamp)
			if t > FIRST + 6 * STEP + 0.1 then canvas.Card.Visible, canvas.Figure.Visible = false, false end
			return
		end
		local since = t - BLOW
		if once("blow") then
			canvas.Crate.Fragile.Visible, canvas.Figure.Visible, canvas.Glow.Visible = false, true, true
			local x, y2 = centre(canvas.Crate)
			Juice.burstAt(x, y2, 30)
			Juice.shardsAt(canvas.Crate, Color3.fromHex("e4a35c"), 22)
		end
		flash(since, 0.4)
		for _, plank in planks do
			plank.object.Visible = since < 1.2
			put(plank.object, plank.vx * since, plank.vy * since + 1500 * since * since, 1, plank.spin * since)
		end
		put(canvas.Figure, 0, -30, 0.5 + 0.6 * over(since / 0.42), -8 * (1 - out(since / 0.4)))
		put(canvas.Glow, 0, -20, 0.6 + 0.6 * out(since / 0.4) + 0.05 * math.sin(t * 5))
		put(canvas.ItemName, 0, 0, over((since - 0.25) / 0.28))
	end
end

---------------------------------------------------------------- playing it

-- id: something of Shared/Products, not a Star pack.
function BuyMoment.play(id: string)
	if gui == nil or GuiService.ReducedMotionEnabled or not inLobby() then return end
	if id == current and os.clock() - startedAt < 1 then return end -- told twice of one purchase
	if playing then stop() end
	current, startedAt = id, os.clock()
	for object in homes do put(object, 0, 0, if object == canvas.ItemName then 0 else 1) end -- the name is tiny instead of hidden: text that was hidden shows its old size for a frame
	gui.Shade.BackgroundTransparency, gui.Flash.BackgroundTransparency = 1, 1
	fill(id)
	local long, draw = ways[Juice.pick("Buy", WAYS)]()
	local done: { [string]: boolean } = {}
	local function once(what: string): boolean
		if done[what] then return false end
		done[what] = true
		return true
	end
	local leaveAt = long - LEAVE
	skipTo = function()
		if os.clock() - startedAt < 0.6 then return end -- still the click that bought it
		leaveAt = math.min(leaveAt, os.clock() - startedAt)
	end
	gui.Enabled = true
	local selected = GuiService.SelectedObject
	if selected then GuiService.SelectedObject = gui.Shade end -- a controller's A skips it instead of buying again
	local function step()
		local t = os.clock() - startedAt
		if t >= leaveAt + LEAVE or not inLobby() then
			stop()
			if selected and selected:IsDescendantOf(player) then GuiService.SelectedObject = selected end
			return
		end
		-- A stick must not wander off to a buy button behind this.
		if GuiService.SelectedObject and GuiService.SelectedObject ~= gui.Shade then
			selected = selected or GuiService.SelectedObject
			GuiService.SelectedObject = gui.Shade
		end
		draw(math.min(t, leaveAt), once)
		local leaving = clamp01((t - leaveAt) / LEAVE)
		gui.Shade.BackgroundTransparency = 1 - Config.BuyShade * clamp01(t / 0.2) * (1 - leaving)
		canvas.Size = UDim2.fromScale(1 - leaving ^ 2, 1 - leaving ^ 2) -- everything together, into the middle
		if leaving > 0 then gui.Flash.BackgroundTransparency = 1 end
	end
	step()
	if gui.Enabled then playing = RunService.PreRender:Connect(step) end
end

function BuyMoment.start()
	local screen = player:WaitForChild("PlayerGui"):WaitForChild("BuyMoment")
	canvas = screen:WaitForChild("Canvas")
	local word, template = canvas:WaitForChild("Word"), screen:WaitForChild("Templates"):WaitForChild("Letter")
	for _, object in canvas:GetChildren() do if object:IsA("GuiObject") then remember(object, W, H) end end
	for _, object in canvas:WaitForChild("Crate"):GetChildren() do remember(object, 372, 492) end
	remember(canvas:WaitForChild("Target"):WaitForChild("New"), 120, 120)
	remember(canvas:WaitForChild("Sign"):WaitForChild("Label"), 460, 150)
	words[canvas.Sign.Label], words[canvas.Crate.Fragile] = 0.74, 0.2
	local wide, all = {}, 0 -- letters by hand, so each can slam in: how wide each is, of its height
	for i = 1, #LETTERS do
		wide[i] = if LETTERS:sub(i, i) == "!" then 0.42 else 0.74
		all += wide[i]
	end
	local at = 380 - all * 150 / 2
	for i = 1, #LETTERS do
		local letter = template:Clone()
		letter.Name, letter.Text = "Letter" .. i, LETTERS:sub(i, i)
		letter.Position = UDim2.fromScale((at + wide[i] * 75) / 760, 0.5)
		at += wide[i] * 150
		remember(letter, 760, 150)
		letter.Parent = word
		letters[i], words[letter] = letter, 1.25
	end
	screen.Shade.Activated:Connect(function() if skipTo then skipTo() end end)
	gui = screen
	put(canvas.ItemName, 0, 0, 0)
end

return BuyMoment
