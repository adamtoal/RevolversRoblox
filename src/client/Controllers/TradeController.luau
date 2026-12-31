--!strict
-- The trade request and the trade window (UI: adamtoal). Drives the hand-built StarterGui.TradeAsk and StarterGui.Trade.
-- Shows what the server says (TradeService) and sends it what the player wants to change; nothing here decides anything.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CaseOdds = require(Shared:WaitForChild("CaseOdds") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Trading = require(Shared:WaitForChild("Config"):WaitForChild("Trading") :: ModuleScript)
local Ui = (script.Parent :: any).Parent:WaitForChild("Ui")
local CaseCards = require(Ui:WaitForChild("CaseCards") :: ModuleScript) :: any
local buttonFx = require(Ui:WaitForChild("ButtonFx") :: ModuleScript) :: any
local lobbyScreen = require(Ui:WaitForChild("LobbyScreen") :: ModuleScript) :: any
local portrait = require(Ui:WaitForChild("Portrait") :: ModuleScript) :: any
local UiSounds = require(Ui:WaitForChild("UiSounds") :: ModuleScript) :: any

-- In a row of the player's guns: parts of the row's height and width.
local CARD_WIDTH, CARD_HEIGHT, CARD_TOP, STEP, EDGE = 158 / 1380, 138 / 172, 14 / 172, 172 / 1380, 10 / 1380
local OWN_MENUS = { ProfileMenu = true, TradeMenu = true } -- a request may come up over these

type State = {
	with: Player, guns: { string }, theirGuns: { string }, ready: boolean, theirReady: boolean, confirmed: boolean,
	theirConfirmed: boolean, stage: string, version: number, wait: number, stock: { [string]: number },
}

local TradeController = {}

-- Set by the others, so they don't have to require each other.
TradeController.message = function(_text: string) end -- the HUD's message
TradeController.say = function(_text: string): boolean return false end -- on the open profile; false when there is none
TradeController.opened = function() end -- closes the profile

local gui: any, board: any, check: any, ask: any
local remote: RemoteEvent
local open: () -> boolean, close: () -> ()
local state: State? = nil
local confirmAt = 0
local filter = "All"
local stockShown = "" -- what the row of guns was drawn from
local cards: { [string]: any } = {}
local asker: Player? = nil
local askUntil, askTime = 0, 1

local function say(text: string)
	if text ~= "" and not TradeController.say(text) then TradeController.message(text) end
end

local function offered(skin: string): number
	local count = 0
	for _, gun in if state then state.guns else {} do if gun == skin then count += 1 end end
	return count
end

local function card(skin: string, parent: Instance, position: UDim2, size: UDim2, onClick: (() -> ())?): any
	local new = gui.Templates.Gun:Clone()
	CaseCards.dress(new, skin)
	new.Name, new.Position, new.Size, new.Visible = "Gun", position, size, true
	if onClick then new.Click.Activated:Connect(onClick) else new.Click:Destroy() end
	new.Parent = parent
	return new
end

local function clear(parent: Instance)
	for _, old in parent:GetChildren() do
		if old.Name == "Gun" then old:Destroy() end
	end
end

-- One side's six places.
local function drawOffer(side: any, guns: { string }, mine: boolean)
	clear(side.Guns)
	for i = 1, Trading.Guns do
		local slot, skin = side.Guns["Slot" .. i], guns[i]
		slot.Visible = skin == nil
		if skin then
			card(skin, side.Guns, slot.Position, slot.Size, if mine then function() remote:FireServer("Remove", skin) end else nil)
		end
	end
end

local function drawStock(now: State)
	local list = {}
	for skin in now.stock do
		if filter == "All" or CaseOdds.rarity(skin) == filter then table.insert(list, skin) end
	end
	local function rank(skin: string): number return table.find(CaseCards.ORDER, CaseOdds.rarity(skin) or "Common") or 0 end
	table.sort(list, function(a, b)
		if rank(a) ~= rank(b) then return rank(a) < rank(b) end
		return CaseCards.name(a) < CaseCards.name(b)
	end)
	local key = {}
	for i, skin in list do key[i] = `{skin}{now.stock[skin]}` end
	local drawn = `{filter}:{table.concat(key, ",")}`
	local row = board.Stock.Row
	if drawn ~= stockShown then
		stockShown = drawn
		clear(row)
		table.clear(cards)
		-- Sizes inside are measured against the whole length of the row.
		local long = math.max(2 * EDGE + #list * STEP, 1)
		row.CanvasSize = UDim2.fromScale(if long > 1 then long * row.Size.X.Scale else 0, 0)
		row.CanvasPosition = Vector2.zero
		for i, skin in list do
			local position, size = UDim2.fromScale((EDGE + (i - 1) * STEP) / long, CARD_TOP), UDim2.fromScale(CARD_WIDTH / long, CARD_HEIGHT)
			local new = card(skin, row, position, size, function()
				local current = state
				if current == nil then return end
				if offered(skin) >= current.stock[skin] then
					remote:FireServer("Remove", skin)
				elseif #current.guns < Trading.Guns then
					remote:FireServer("Add", skin)
				end
			end)
			new.Copies.Visible, new.Copies.Label.Text = now.stock[skin] > 1, `x{now.stock[skin]}`
			cards[skin] = new
		end
		board.Stock.None.Visible = #list == 0
		board.Stock.None.Text = if next(now.stock) == nil then "You have no guns from cases yet" else `You have no {filter} guns`
	end
	for skin, one in cards do one.Ring.Visible = offered(skin) > 0 end
end

-- "You give" and "You get": as big as their number allows.
local function drawSum(side: any, guns: { string })
	clear(side.Guns)
	side.Nothing.Visible = #guns == 0
	local columns = if #guns == 1 then 1 else 2
	local rows = math.ceil(#guns / columns)
	local high = if #guns == 1 then 140 elseif rows <= 2 then 108 else 78 -- of the 264 there are
	local wide, gap = high * 200 / 140, 10
	local left, top = (352 - columns * wide - (columns - 1) * gap) / 2, (264 - rows * high - (rows - 1) * gap) / 2
	for i, skin in guns do
		local column, line = (i - 1) % columns, (i - 1) // columns
		card(skin, side.Guns, UDim2.fromScale((left + column * (wide + gap)) / 352, (top + line * (high + gap)) / 264), UDim2.fromScale(wide / 352, high / 264))
	end
end

local function drawConfirm()
	local now = state
	if now == nil then return end
	local left = confirmAt - os.clock()
	local wait = check.Board.Wait
	wait.Visible = now.confirmed or now.stage == "Saving" or left > 0
	check.Board.Confirm.Visible = not wait.Visible
	check.Board.Cancel.Visible = now.stage ~= "Saving"
	wait.Top.Label.Text = if now.stage == "Saving" then "Trading..." elseif now.confirmed then "Waiting..." else `Confirm in {math.max(math.ceil(left), 1)}`
end

local function draw(now: State)
	drawOffer(board.Own, now.guns, true)
	drawOffer(board.Other, now.theirGuns, false)
	for side, ready in { [board.Own] = now.ready, [board.Other] = now.theirReady } :: { [any]: boolean } do
		side.Ready.Visible, side.Choosing.Visible = ready, not ready
	end
	drawStock(now)
	board.Ready.Visible, board.Unready.Visible = not now.ready, now.ready
	local checking = now.stage ~= "Open"
	if checking and not check.Visible then
		drawSum(check.Board.Give, now.guns)
		drawSum(check.Board.Get, now.theirGuns)
	end
	check.Visible = checking
	drawConfirm()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then -- never left on a button that has just gone
		local at = GuiService.SelectedObject
		if now.stage == "Saving" then
			GuiService.SelectedObject = nil
		elseif checking then
			GuiService.SelectedObject = check.Board.Cancel
		elseif at == nil or not at:IsDescendantOf(board) or at == board.Ready or at == board.Unready then
			GuiService.SelectedObject = if now.ready then board.Unready else board.Ready
		end
	end
end

local function onState(new: State)
	local first = state == nil
	state, confirmAt = new, os.clock() + new.wait
	if first then
		if not open() then -- the match took them out of the saloon meanwhile
			state = nil
			remote:FireServer("Leave")
			return
		end
		TradeController.opened()
		filter, stockShown = "All", ""
		for _, button in board.Filters:GetChildren() do TradeController.paint(button, button.Name == filter) end
		board.Other.Label.Text = new.with.DisplayName
		portrait(board.Own.Portrait.View, Players.LocalPlayer, true)
		portrait(board.Other.Portrait.View, new.with, true)
	end
	draw(new)
end

local function onOver(text: string)
	state = nil
	check.Visible = false
	close()
	say(text)
end

-- A filter button is gold while it is the one chosen, else brown; both looks are on the two buttons as built.
local looks: { [boolean]: { any } } = {}
function TradeController.paint(button: any, chosen: boolean)
	local look = looks[chosen]
	button.BackgroundColor3, button.Top.Rim.BackgroundColor3, button.Top.Face.UIGradient.Color = look[1], look[2], look[3]
end

---------------------------------------------------------------- the request

local function answer(yes: boolean, busy: boolean?)
	if asker == nil then return end
	asker = nil
	ask.Visible = false
	remote:FireServer("Answer", yes, busy)
end

local function inOtherMenu(): boolean
	for _, context in ReplicatedStorage:GetChildren() do
		if context:IsA("InputContext") and context.Enabled and context.Name:sub(-4) == "Menu" and not OWN_MENUS[context.Name] then return true end
	end
	return false
end

local function onAsked(from: Player, seconds: number)
	asker, askTime, askUntil = from, seconds, os.clock() + seconds
	if inOtherMenu() then
		answer(false, true)
		return
	end
	ask.Label.Text = from.DisplayName
	portrait(ask.Portrait.View, from, true)
	ask.Visible = true
	UiSounds.play("TradeAsk")
end

function TradeController.ask(who: Player)
	remote:FireServer("Ask", who)
end

local function step()
	if asker then
		ask.Time.Left.Size = UDim2.fromScale(math.clamp((askUntil - os.clock()) / askTime, 0, 1), 1)
		if inOtherMenu() then answer(false, true) end
	end
	if state == nil then return end
	if not gui.Enabled and state.stage ~= "Open" and open() then -- B while confirming only goes back to the offers
		if state.stage == "Check" then remote:FireServer("Unready") end
	elseif not gui.Enabled then -- closed with the controller's B, or by the start of a match
		state = nil
		check.Visible = false
		remote:FireServer("Leave")
	elseif check.Visible then
		drawConfirm()
	end
end

function TradeController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui, ask = playerGui:WaitForChild("Trade"), playerGui:WaitForChild("TradeAsk"):WaitForChild("Canvas"):WaitForChild("Board")
	board, check = gui:WaitForChild("Canvas"):WaitForChild("Board"), gui.Canvas:WaitForChild("Check")
	gui:WaitForChild("Templates"):WaitForChild("Gun")
	remote = Remotes.get("Trade")
	open, close = lobbyScreen(gui, board.Ready)

	for chosen, button in { [true] = board.Filters.All, [false] = board.Filters.Mythic } :: { [boolean]: any } do
		looks[chosen] = { button.BackgroundColor3, button.Top.Rim.BackgroundColor3, button.Top.Face.UIGradient.Color }
	end
	for _, button in board.Filters:GetChildren() do
		buttonFx(button, function()
			filter = button.Name
			for _, other in board.Filters:GetChildren() do TradeController.paint(other, other == button) end
			if state then drawStock(state) end
		end)
	end
	local function version(action: string): () -> ()
		return function()
			if state then remote:FireServer(action, state.version) end
		end
	end
	buttonFx(board.Close, function() remote:FireServer("Leave") end)
	buttonFx(board.Ready, function()
		local now = state
		if now and #now.guns + #now.theirGuns == 0 then say("Add a gun first") else version("Ready")() end
	end)
	buttonFx(board.Unready, version("Unready"))
	local function writeHint()
		board.Hint.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "Tap a gun to add it" else "Click a gun to add it"
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(writeHint)
	writeHint()
	buttonFx(check.Board.Cancel, version("Unready"))
	buttonFx(check.Board.Confirm, version("Confirm"))
	buttonFx(ask.Accept, function() answer(true) end)
	buttonFx(ask.Decline, function() answer(false) end)

	remote.OnClientEvent:Connect(function(action: string, ...: any)
		if action == "State" then
			onState(...)
		elseif action == "Over" then
			onOver(...)
		elseif action == "Asked" then
			onAsked(...)
		elseif action == "AskOver" then
			asker = nil
			ask.Visible = false
		elseif action == "Say" then
			say(...)
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return TradeController
