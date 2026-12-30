--!strict
-- The cases menu (StarterGui.Cases.Browse): every case on the left, the chosen one in the middle (3D, CaseStage), and what is
-- inside it with the exact odds on the right. Only shows things and says what was pressed; CaseController does the rest.
-- A case's picture and card colours are attributes on its model: Icon, CardLight, CardDark.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CaseOdds = require(Shared:WaitForChild("CaseOdds") :: ModuleScript) :: any
local Cases = require(Shared:WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local robuxWindow = require(script.Parent:WaitForChild("RobuxWindow") :: ModuleScript) :: any
local BuyMoment = require(script.Parent:WaitForChild("BuyMoment") :: ModuleScript) :: any
local buttonFx = require(script.Parent:WaitForChild("ButtonFx") :: ModuleScript) :: any
local RobuxPrice = require(script.Parent:WaitForChild("RobuxPrice") :: ModuleScript) :: any
local UiSounds = require(script.Parent:WaitForChild("UiSounds") :: ModuleScript) :: any
local CaseCards = require(script.Parent:WaitForChild("CaseCards") :: ModuleScript) :: any

-- Sizes in the pixels of a 1600 x 900 screen; the window is what can be seen of a list.
local CASES_WINDOW, INSIDE_WINDOW = Vector2.new(334, 648), Vector2.new(334, 554)
local EDGE, GAP = 14, 13
local CASE_TALL, HEAD_TALL, SKIN_TALL = 138, 40, 126
local GET_STARS = "Get Stars"
local GRAY = Color3.fromHex("9a9a9a")

local CaseMenu = {}
CaseMenu.case = "" -- the chosen case
CaseMenu.count = 1 -- how many to open
CaseMenu.getStars = function() end -- to the shop's Stars; HudController fills this in

type Pressed = { choose: (string) -> (), open: (string, number) -> (), close: () -> () }
local browse: any, canvas: any, templates: any
local pressed: Pressed
local ids: { string } = {}
local cards: { [string]: any } = {}
local owned: { [string]: number } = {}
local skins: { [string]: boolean } = {}

local function commas(n: number): string
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

function CaseMenu.percent(chance: number): string
	return string.format("%.4g%%", chance * 100)
end

function CaseMenu.owned(caseId: string): number
	return owned[caseId] or 0
end

function CaseMenu.total(): number -- of every kind together
	local total = 0
	for _, count in owned do total += count end
	return total
end

-- Sizes a list to its content and returns how to place something in it.
local function layout(list: ScrollingFrame, window: Vector2, tall: number): (GuiObject, number, number, number, number) -> ()
	local total = math.max(tall, window.Y)
	list.CanvasSize = UDim2.fromScale(0, total / window.Y * list.Size.Y.Scale) -- measured against the list's parent
	list.ScrollingEnabled = tall > window.Y
	return function(object: GuiObject, x: number, y: number, wide: number, high: number)
		object.Position, object.Size = UDim2.fromScale(x / window.X, y / total), UDim2.fromScale(wide / window.X, high / total)
		object.Visible = true
		object.Parent = list
	end
end

local function buildList()
	local wide = CASES_WINDOW.X - 2 * EDGE
	local place = layout(canvas.Left.List, CASES_WINDOW, 2 * EDGE + #ids * (CASE_TALL + GAP) - GAP)
	for i, caseId in ids do
		local case = Cases.Cases[caseId]
		local look = (ReplicatedStorage :: any).Assets.Cases[case.Model]
		local card = templates.CaseCard:Clone()
		card.Name, card.LayoutOrder = caseId, i
		card.UIGradient.Color = ColorSequence.new(look:GetAttribute("CardLight"), look:GetAttribute("CardDark"))
		card.Icon.Image, card.Label.Text, card.Price.Label.Text = look:GetAttribute("Icon"), case.DisplayName, commas(case.Price.Stars)
		card.Activated:Connect(function() CaseMenu.choose(caseId) end)
		place(card, EDGE, EDGE + (i - 1) * (CASE_TALL + GAP), wide, CASE_TALL)
		cards[caseId] = card
	end
end

local function buildInside()
	local list = canvas.Right.List
	for _, child in list:GetChildren() do child:Destroy() end
	local groups: { [string]: { any } } = {}
	for _, entry in CaseOdds.chances(CaseMenu.case) do
		groups[entry.rarity] = groups[entry.rarity] or {}
		table.insert(groups[entry.rarity], entry)
	end
	local tall = 2 * EDGE - GAP
	for _, group in groups do tall += HEAD_TALL + 10 + math.ceil(#group / 2) * (SKIN_TALL + GAP) + 3 end
	local place = layout(list, INSIDE_WINDOW, tall)
	list.CanvasPosition = Vector2.zero
	local y, wide = EDGE, INSIDE_WINDOW.X - 2 * EDGE
	for _, rarity in CaseCards.ORDER do
		local group = groups[rarity]
		if group == nil then continue end
		local head, chance = templates.Section:Clone(), 0
		for _, entry in group do chance += entry.chance end
		local colors = CaseCards.colors(rarity)
		head.UIGradient.Color = ColorSequence.new(colors[1], colors[2])
		head.Label.Text, head.Chance.Text = rarity, CaseMenu.percent(chance)
		place(head, EDGE, y, wide, HEAD_TALL)
		y += HEAD_TALL + 10
		for i, entry in group do
			local card = templates.SkinCard:Clone()
			CaseCards.dress(card, entry.skin)
			card.Check.Visible = skins[entry.skin] == true
			card.Chance.Visible, card.Chance.Text = #group > 1, CaseMenu.percent(entry.chance)
			local alone = i == #group and i % 2 == 1 -- the last of an odd number fills its row
			local half = (wide - GAP) / 2
			place(card, EDGE + (if i % 2 == 0 then half + GAP else 0), y + math.floor((i - 1) / 2) * (SKIN_TALL + GAP), if alone then wide else half, SKIN_TALL)
		end
		y += math.ceil(#group / 2) * (SKIN_TALL + GAP) + 3
	end
end

local function setButton(button: any, on: boolean)
	button.Active, button.Selectable, button.Interactable = on, on, on
	button.Top.Face.BackgroundColor3 = if on then Color3.new(1, 1, 1) else GRAY
	button.Top.Label.TextTransparency = if on then 0 else 0.45
end

local function refresh()
	local have = CaseMenu.owned(CaseMenu.case)
	if CaseMenu.count > have then CaseMenu.count = 1 end
	for caseId, card in cards do
		local n = owned[caseId] or 0
		card.Ring.Visible = caseId == CaseMenu.case
		card.Count.Visible, card.Price.Visible, card.Count.Label.Text = n > 0, n == 0, "×" .. commas(n)
	end
	local case = Cases.Cases[CaseMenu.case]
	canvas.ItemName.Text = case.DisplayName .. " Case"
	canvas.Own.Text = if have > 0 then `You own {commas(have)}` else "You don't own this case yet"
	local several = have > 1
	for _, n in Cases.OpenCounts do
		local button = canvas["Count" .. n]
		button.Visible = several
		setButton(button, have >= n)
		local lit = n == CaseMenu.count and have >= n
		button.Top.Face.Gold.Enabled, button.Top.Face.Brown.Enabled = lit, not lit
	end
	-- Without the count buttons, Open stands in the middle.
	canvas.Open.Position = UDim2.fromScale((if several then 767 else 635) / 1600, canvas.Open.Position.Y.Scale)
	canvas.Open.Top.Label.Text = if CaseMenu.count > 1 then "Open ×" .. CaseMenu.count else "Open"
	setButton(canvas.Open, have > 0)
	canvas.BuyStars.Top.Label.Text, canvas.BuyRobux.Top.Label.Text = commas(case.Price.Stars), RobuxPrice.text(CaseMenu.case)
	canvas.BuyRobux.Visible = Players.LocalPlayer:GetAttribute("PaidRandom") == true -- some countries don't allow it
end

function CaseMenu.choose(caseId: string)
	if caseId == CaseMenu.case then return end
	CaseMenu.case, CaseMenu.count = caseId, 1
	buildInside()
	refresh()
	pressed.choose(caseId)
end

-- What the server says the player has.
function CaseMenu.setState(newOwned: { [string]: number }, newSkins: { [string]: boolean })
	if browse and browse.Visible and (newOwned[CaseMenu.case] or 0) > CaseMenu.owned(CaseMenu.case) then
		local bought = CaseMenu.case
		task.spawn(function()
			robuxWindow()
			UiSounds.play("Buy")
			BuyMoment.play(bought)
		end)
	end
	owned, skins = newOwned, newSkins
	if #ids > 0 then
		buildInside()
		refresh()
	end
end

function CaseMenu.show(on: boolean)
	browse.Visible = on
	if on then refresh() end
	canvas.Hint.Visible = true
end

-- While the server is asked nothing else can be opened.
function CaseMenu.wait(on: boolean)
	setButton(canvas.Open, not on and CaseMenu.owned(CaseMenu.case) > 0)
end

function CaseMenu.say(text: string)
	canvas.Own.Text = text
end

function CaseMenu.focus()
	GuiService.SelectedObject = if canvas.Open.Selectable then canvas.Open else cards[CaseMenu.case]
end

function CaseMenu.build(gui: any, whenPressed: Pressed)
	browse, templates, pressed = gui.Browse, gui.Templates, whenPressed
	canvas = browse.Canvas
	for caseId in Cases.Cases do table.insert(ids, caseId) end
	table.sort(ids, function(a, b) return Cases.Cases[a].Order < Cases.Cases[b].Order end)
	CaseMenu.case = ids[1]
	buildList()
	buildInside()
	refresh()
	for _, n in Cases.OpenCounts do
		buttonFx(canvas["Count" .. n], function()
			CaseMenu.count = n
			refresh()
		end)
	end
	buttonFx(canvas.Open, function() pressed.open(CaseMenu.case, CaseMenu.count) end)
	buttonFx(canvas.Close, function() pressed.close() end)
	buttonFx(canvas.BuyStars, function()
		local missing = Cases.Cases[CaseMenu.case].Price.Stars - ((Players.LocalPlayer:GetAttribute("Stars") or 0) :: number)
		if missing <= 0 then
			Remotes.get("BuyCase"):FireServer(CaseMenu.case)
		elseif canvas.BuyStars.Top.Label.Text == GET_STARS then
			CaseMenu.getStars()
		else -- too few: says so, and the button now leads to more
			UiSounds.play("TooFew")
			CaseMenu.say(`You need {commas(missing)} more Stars`)
			if Players.LocalPlayer:GetAttribute("PaidRandom") then canvas.BuyStars.Top.Label.Text = GET_STARS end
		end
	end)
	buttonFx(canvas.BuyRobux, function() Remotes.get("BuyItem"):FireServer(CaseMenu.case) end) -- the exact chances are on screen next to it
	Players.LocalPlayer:GetAttributeChangedSignal("PaidRandom"):Connect(refresh)
	RobuxPrice.changed:Connect(refresh)
end

return CaseMenu
