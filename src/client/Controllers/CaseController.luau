--!strict
-- Cases (UI and code: adamtoal). Drives the hand-built StarterGui.Cases; the look lives there.
-- The menu (Ui/CaseMenu) opens with its button under Loadout, or K. From there:
--   several at once -> quick reels side by side (Ui/CaseReels).
--   one -> the server picks and SAVES the reward (CaseService) while the case drops in (Ui/CaseBox) -> it opens, the
--   camera pushes into the screen inside it (a click skips to there) -> on that screen the wheel spins and lands on it -> one of the
--   openings for its rarity (Ui/CaseOpenings) -> the real gun to turn and fire (Ui/CaseStage), Equip and Done.
-- The wheel only shows the server's answer. The other cards on it are drawn with the case's real odds, so rare skins
-- never roll past more often than they should.
-- STUDIO ONLY for now: there is no shop yet. Small test buttons at the bottom left:
--   Give = the server gives a few of every case. Rare / Epic / Legendary = look at that tier's openings in turn; nothing is won or saved.
--   Cases = the next case model with a made-up reward; nothing is won or saved.
--   Forget = the server forgets every case and every skin won from cases.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CaseOdds = require(Shared:WaitForChild("CaseOdds") :: ModuleScript) :: any
local Cases = require(Shared:WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local Ui = script.Parent.Parent:WaitForChild("Ui")
local buttonFx = require(Ui:WaitForChild("ButtonFx") :: ModuleScript) :: any
local Openings = require(Ui:WaitForChild("CaseOpenings") :: ModuleScript) :: any
local CaseBox = require(Ui:WaitForChild("CaseBox") :: ModuleScript) :: any
local CaseSounds = require(Ui:WaitForChild("CaseSounds") :: ModuleScript) :: any
local CaseCards = require(Ui:WaitForChild("CaseCards") :: ModuleScript) :: any
local CaseMenu = require(Ui:WaitForChild("CaseMenu") :: ModuleScript) :: any
local CaseReels = require(Ui:WaitForChild("CaseReels") :: ModuleScript) :: any
local Stage = require(Ui:WaitForChild("CaseStage") :: ModuleScript) :: any
local inLobby = require(Ui:WaitForChild("InLobby") :: ModuleScript) :: any

local CASE = "Outlaw" -- for the test buttons
local OPEN_KEY = Enum.KeyCode.K
local SPIN = 6.5 -- seconds the wheel turns
local ROLL = 44 -- cards that go past
local FIRST = 3 -- cards left of the pointer when it starts
local SPEED_UP = 0.07 -- part of SPIN spent getting up to speed
local FADE = 2.5 -- how gently it slows down; higher = longer crawl at the end
local STEP = 306 / 1448 -- from one card to the next, in widths of the window
local CARD = 290 / 1448
local SETTLE = 0.38 -- seconds to slide to the middle of the won card
local ANSWER_WAIT = 12 -- seconds to wait for the server
local SHOW = 1.5 -- seconds the case is on show before it opens
local LOAD_WAIT = 2 -- longest wait for the case's picture, the first time
local ON_SCREEN = 0.99 -- the wheel's width next to the screen inside the case
local DRAG_SPEED = 0.006 -- radians per pixel on a 900 pixel tall screen
local STICK_SPEED = 3
local DEMOS = 3 -- shots the gun shows by itself before it waits for the Fire button
local HIDE = { "Hud", "Scoreboard", "Crosshair", "KillEffects", "KillFeed", "Loadout", "MapVote", "EliminatedBy" }

local CaseController = {}

local player = Players.LocalPlayer
local random = Random.new()
local gui: any, menu: any, canvas: any, wheel: any, result: any, strip: any
local menuInput: InputContext
local testBar: ScreenGui? = nil -- Studio only
local mode = "" -- see enter
local fromMenu = false -- where Done goes back to
local asking = false -- waiting for the server
local finished = false -- the reward is on show
local threads: { thread } = {} -- everything the current opening runs
local hidden: { ScreenGui } = {}
local lastOpening: { [string]: number } = {}
local skipped = false -- the player clicked past the case
local shownSkin = ""
local demoing = false
local dragging: InputObject? = nil
local stick = Vector2.zero
local homes: { [Instance]: UDim2 } = {}

---------------------------------------------------------------- small helpers

local function clamp01(x: number): number return math.clamp(x, 0, 1) end

local function also(fn: () -> ())
	table.insert(threads, task.spawn(fn))
end

local function play(seconds: number, fn: (number) -> ())
	local began = os.clock()
	while true do
		local u = clamp01((os.clock() - began) / seconds)
		fn(u)
		if u >= 1 then return end
		RunService.PreRender:Wait()
	end
end

local function newCard(skin: string): any
	local card = gui.Templates.Card:Clone()
	card.Visible = true
	CaseCards.dress(card, skin)
	return card
end

local chances: { any } = {}
local function anySkin(): string
	return CaseOdds.pick(chances, random:NextNumber()).skin
end

---------------------------------------------------------------- open and close

local function cancelAll()
	local mine = coroutine.running()
	for _, thread in threads do
		if thread ~= mine and coroutine.status(thread) ~= "dead" then task.cancel(thread) end
	end
	table.clear(threads)
end

local function resetScreen()
	CaseSounds.stopAll()
	Stage.clear()
	menu.Canvas.Fx:ClearAllChildren()
	menu.Flash.BackgroundTransparency = 1
	menu.BarTop.Size, menu.BarBottom.Size = UDim2.fromScale(1, 0), UDim2.fromScale(1, 0)
	menu.Dim.BackgroundTransparency = 0.45
	wheel.Visible, wheel.GroupTransparency, wheel.Position, wheel.Scale.Scale = true, 0, UDim2.fromScale(0.5, 0.5), 1
	for _, child in wheel:GetChildren() do
		if child.Name == "Card" or child.Name == "Won" then child:Destroy() end
	end
	wheel.Bullet.Visible, wheel.Bullet.Position, wheel.Bullet.Rotation = true, homes[wheel.Bullet], 0
	wheel.Notch.Visible = true
	strip.Visible, strip.Position = true, UDim2.fromScale(0, 0)
	strip:ClearAllChildren()
	result.Visible = false
	finished, demoing, dragging, skipped = false, false, nil, false
end

local function setSkip(on: boolean) -- off while there are buttons on screen: A presses those
	(menuInput :: any).Skip.Enabled = on
end

-- "" is closed. "Menu": choosing a case. "Case": opening one. "Reels": opening several.
local function enter(new: string)
	local was = mode
	mode = new
	cancelAll()
	resetScreen()
	if (was == "") ~= (new == "") then
		Stage.setOpen(new ~= "")
		menuInput.Enabled = new ~= ""
		GuiService.TouchControlsEnabled = new == ""
	end
	GuiService.SelectedObject = nil
	menu.Visible = new == "Case"
	CaseMenu.show(new == "Menu")
	CaseReels.show(new == "Reels")
	setSkip(new == "Case" or new == "Reels")
	if new == "" then
		for _, other in hidden do other.Enabled = true end
		table.clear(hidden)
	end
end

---------------------------------------------------------------- the case

-- The case drops in, waits for `ready` (the server's answer), opens, and the camera ends on the screen inside it.
-- False when the opening failed.
local function openCase(look: string, ready: () -> boolean?): boolean
	if not Stage.showCase(look) then -- no such model: just the wheel
		while ready() == nil do task.wait() end
		return ready() == true
	end
	local pose, shot = CaseBox.pose, Stage.shot
	local function act(seconds: number, fn: (number) -> ())
		local began = os.clock()
		while not skipped do
			local u = clamp01((os.clock() - began) / seconds)
			fn(u)
			if u >= 1 then return end
			RunService.PreRender:Wait()
		end
		fn(1)
	end
	local function sound(name: string, pitch: number, loud: number)
		if not skipped then CaseSounds.play(name, pitch, loud) end
	end
	local colors = CaseBox.colors()
	Stage.setColor(colors[1], colors[2])
	menu.Dim.BackgroundTransparency, wheel.GroupTransparency = 1, 1
	shot.glow = 0.25

	pose.height = 6.5
	local asked = os.clock()
	while not Stage.caseReady() and os.clock() - asked < LOAD_WAIT do task.wait() end
	act(0.4, function(u) pose.height, pose.tilt = 6.5 * (1 - u * u), 0.35 * (1 - u) end)
	sound("Land", 0.7, 1.2)
	CaseBox.puff()
	act(0.4, function(u)
		local hop = math.exp(-4 * u) * math.abs(math.sin(u * 9))
		pose.height, pose.tilt, shot.shake = 0.3 * hop, -0.05 * hop, 1.2 * math.exp(-7 * u)
	end)
	act(SHOW - 0.4, function() end)
	while ready() == nil do task.wait() end
	if not ready() then return false end

	act(0.4, function(u) pose.rattle = u end)
	sound("Cock", 1, 1.2)
	act(0.22, function(u) pose.rattle, pose.open = 1 - u, 0.3 * u end)
	if not skipped then Stage.burst(colors[1], 0.8) end
	act(0.45, function(u)
		pose.open = 0.3 + 0.7 * u
		shot.rays, shot.glow = 0.7 * u, 0.25 + 0.4 * u
	end)
	sound("Land", 0.8, 1)
	act(0.3, function(u) shot.shake = 0.8 * math.exp(-6 * u) end)
	sound("Whoosh", 1, 0.6)
	act(1, function(u)
		pose.dive = u
		pose.glare = 1 - clamp01((u - 0.3) / 0.5)
		shot.shake = 0
	end)
	shot.rays = 0
	return true
end

-- Through the screen and onto the stage behind it, which shows the same picture.
local function leaveCase()
	if not CaseBox.shown() then return end
	play(0.35, function(u)
		CaseBox.pose.through = u * u
		menu.Dim.BackgroundTransparency = 1 - 0.55 * u
		CaseBox.pose.lit = 0.28 / (1 - 0.55 * u)
	end)
	CaseBox.hide()
	Stage.shot.glow, Stage.shot.shake = 0, 0
	wheel.Scale.Scale, wheel.Position = 1, UDim2.fromScale(0.5, 0.5)
end

---------------------------------------------------------------- the wheel

-- How far the wheel has turned (0..1) at time t (0..1): up to speed quickly, then slowing smoothly to nothing.
local WHOLE = SPEED_UP / 2 + (1 - SPEED_UP) / (FADE + 1)
local function travel(t: number): number
	if t < SPEED_UP then return t * t / (2 * SPEED_UP) / WHOLE end
	return (SPEED_UP / 2 + (1 - SPEED_UP) / (FADE + 1) * (1 - ((1 - t) / (1 - SPEED_UP)) ^ (FADE + 1))) / WHOLE
end

local function spin(skin: string): { string }
	local goal = FIRST + ROLL
	local skins: { string } = {}
	for i = 0, goal + 4 do
		skins[i] = if i == goal then skin else anySkin()
		local card = newCard(skins[i])
		card.Position = UDim2.fromScale(i * STEP, card.Position.Y.Scale)
		card.Parent = strip
	end
	local function place(p: number) strip.Position = UDim2.fromScale(0.5 - CARD / 2 - p * STEP, 0) end
	local stop = goal + random:NextNumber(-0.4, 0.4) -- anywhere on the won card
	local last, flick, before = FIRST, 0, os.clock()
	play(SPIN, function(t)
		local p = FIRST + (stop - FIRST) * travel(t)
		place(p)
		local edge, now = math.floor(p + 0.5), os.clock()
		if edge > last then
				last, flick = edge, 1
				CaseSounds.tick()
			end
		wheel.Bullet.Rotation = 24 * flick
		flick *= math.exp(-13 * (now - before))
		before = now
	end)
	task.wait(0.12)
	play(SETTLE, function(u) place(stop + (goal - stop) * (1 - (1 - u) ^ 3)) end)
	wheel.Bullet.Rotation = 0
	return skins
end

---------------------------------------------------------------- the reward

local function flash(strength: number)
	if GuiService.ReducedMotionEnabled then strength *= 0.3 end
	menu.Flash.BackgroundTransparency = 1 - strength
	TweenService:Create(menu.Flash, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
end

local function ring(color: Color3, wait: number)
	also(function()
		task.wait(wait)
		local f, round, edge = Instance.new("Frame"), Instance.new("UICorner"), Instance.new("UIStroke")
		f.AnchorPoint, f.Position, f.BackgroundTransparency, f.SizeConstraint = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.38), 1, Enum.SizeConstraint.RelativeYY
		round.CornerRadius, round.Parent = UDim.new(0.5, 0), f
		edge.Color, edge.StrokeSizingMode, edge.Parent = color, Enum.StrokeSizingMode.ScaledSize, f
		f.Parent = menu.Canvas.Fx
		play(0.9, function(u)
			local size = 0.2 + 2.1 * (1 - (1 - u) ^ 3)
			f.Size = UDim2.fromScale(size, size)
			edge.Thickness, edge.Transparency = 0.06 * (1 - u) ^ 2 + 0.002, u
		end)
		f:Destroy()
	end)
end

-- The big moment every opening builds up to.
local function hit(color: Color3, power: number)
	flash(0.9)
	CaseSounds.win(power)
	Stage.burst(color, power)
	for i = 1, math.round(power * 2) do ring(if i % 2 == 0 then color else Color3.new(1, 1, 1), 0.09 * (i - 1)) end
	local shot = Stage.shot
	also(function()
		play(0.22, function(u)
			wheel.GroupTransparency = math.max(wheel.GroupTransparency, u)
			wheel.Scale.Scale = 1 + 0.25 * u
			menu.Dim.BackgroundTransparency = math.max(menu.Dim.BackgroundTransparency, 0.45 + 0.55 * u)
		end)
		wheel.Visible = false
	end)
	also(function()
		play(3, function(u)
			local t = u * 3
			shot.shake = 1.1 * power * math.exp(-6 * t)
			local on = clamp01(t / 0.35) * (1 - 0.55 * clamp01((t - 1) / 1.6)) -- bright at first, calm once you look at the gun
			shot.rays, shot.glow = 0.75 * math.min(power, 1.3) * on, 0.6 * math.min(power, 1.4) * on
		end)
	end)
end

local function refreshEquip()
	local worn = player:GetAttribute("EquippedRevolvers") == shownSkin
	result.Equip.Top.Label.Text = if worn then "Equipped" else "Equip"
	result.Equip.Top.Face.BackgroundColor3 = if worn then Color3.fromHex("a8a8a8") else Color3.new(1, 1, 1)
end

-- Fires the skin's real shot at a target that pops up, with the camera easing out to see it land.
local function demo()
	if demoing or not Stage.canFire() then return end
	demoing = true
	also(function()
		local shot = Stage.shot
		local function view(u: number)
			local v = u * u * (3 - 2 * u)
			shot.zoom, shot.x = 1 + 0.55 * v, 1.55 * v
		end
		play(0.4, function(u)
			view(u)
			Stage.poseTarget(clamp01(0.01 + 1 + 2.7 * (u - 1) ^ 3 + 1.7 * (u - 1) ^ 2), 0)
		end)
		Stage.fire(Stage.targetPosition(), true)
		play(1.5, function(u)
			local t = u * 1.5
			Stage.poseTarget(1, (1 - math.exp(-9 * math.max(0, t - 0.05))) * 0.9)
			shot.shake = 0.35 * math.exp(-9 * t)
		end)
		play(0.45, function(u)
			view(1 - u)
			Stage.poseTarget(1 - u, 0.9)
		end)
		Stage.poseTarget(0, 0)
		demoing = false
	end)
end

local function showResult(opening: any)
	local skin, rarity = opening.skin, opening.rarity
	shownSkin, finished = skin, true
	setSkip(false)
	Stage.free = true
	Stage.touch()
	for _, name in { "Tags", "ItemName" } do -- a label that was hidden shows its old text for one frame; a new one doesn't
		local old = result[name]
		old:Clone().Parent = result
		old:Destroy()
	end
	local tags = result.Tags
	tags.Rarity.Label.Text, tags.Rarity.UIGradient.Color = rarity, CaseCards.gradient(rarity)
	tags.New.Visible, tags.Duplicate.Visible = not opening.duplicate, opening.duplicate
	tags.Duplicate.Stars.Text = "+" .. opening.stars
	result.ItemName.Text = CaseCards.name(skin)
	result.Hint.Visible, tags.Visible, result.Equip.Visible, result.Done.Visible, result.Fire.Visible = false, true, false, false, false
	refreshEquip()
	result.Visible = true
	play(0.32, function(u) result.ItemName.Scale.Scale = 1 + 0.8 * (1 - (1 + 2.7 * (u - 1) ^ 3 + 1.7 * (u - 1) ^ 2)) end) -- the name slams in
	task.wait(0.15)
	result.Equip.Visible, result.Done.Visible, result.Fire.Visible, result.Hint.Visible = true, true, true, true
	for _ = 1, DEMOS do
		task.wait(0.7)
		while dragging or demoing do task.wait() end
		if not result.Fire.Visible or result:GetAttribute("Used") then return end
		demo()
		task.wait(4)
	end
end

local function reveal(opening: any, skins: { string }, which: number?)
	local rarity = opening.rarity
	local tones = CaseCards.colors(rarity)
	local color = tones[1]
	also(leaveCase)
	local won = newCard(opening.skin)
	won.Name, won.AnchorPoint, won.ZIndex = "Won", Vector2.new(0.5, 0.5), 6
	won.Position, won.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(290 / 1600, 220 / 900)
	won.Label.Visible, won.Rarity.Visible, won.Ring.Visible = false, false, true
	local scale = Instance.new("UIScale")
	scale.Name, scale.Parent = "Scale", won
	won.Parent = wheel
	for _, card in strip:GetChildren() do card.Hot.BackgroundColor3, card.Hot.BackgroundTransparency = Color3.new(0, 0, 0), 0.45 end
	wheel.Notch.Visible = false
	CaseSounds.play("Land")
	play(0.35, function(u) scale.Scale = 1 + 0.17 * (1 + 2.7 * (u - 1) ^ 3 + 1.7 * (u - 1) ^ 2) end)
	while CaseBox.shown() do task.wait() end
	Stage.setColor(color, tones[2])

	local list = Openings.tiers[rarity] or Openings.tiers.Common
	local index = which
	if index == nil then
		index = random:NextInteger(1, #list - 1)
		if index >= (lastOpening[rarity] or #list) then index += 1 end -- never the same one twice in a row
	end
	lastOpening[rarity] = index :: number
	local bullet = homes[wheel.Bullet]
	list[index :: number]({
		play = play, also = also, wait = task.wait, stage = Stage, color = color, skin = opening.skin, template = CaseCards.model(opening.skin),
		sound = CaseSounds, wheel = wheel, card = won, bullet = wheel.Bullet, bulletX = bullet.X.Scale, bulletY = bullet.Y.Scale, strip = strip, fx = menu.Canvas.Fx,
		newCard = newCard, dress = CaseCards.dress, anySkin = anySkin, flash = flash,
		skinAt = function(offset: number) return skins[FIRST + ROLL + offset] end,
		hit = function(power: number) hit(color, power) end,
		veil = function(amount: number) menu.Dim.BackgroundTransparency = 1 - 0.55 * amount end,
		bars = function(size: number) menu.BarTop.Size, menu.BarBottom.Size = UDim2.fromScale(1, size), UDim2.fromScale(1, size) end,
	})
	showResult(opening)
end

---------------------------------------------------------------- asking the server

-- The saved openings, or nil and why not. A failed save is asked for again with the same ID, which can't win twice.
local function request(caseId: string, method: string, count: number): ({ any }?, string?)
	local id = HttpService:GenerateGUID(false)
	local answer: { any }? = nil
	local listening = Remotes.get("CaseOpened").OnClientEvent:Connect(function(requestId: string, openings: { any }?, problem: string?)
		if requestId == id then answer = { openings = openings, problem = problem } :: any end
	end)
	local problem = "NoAnswer"
	for _ = 1, 3 do
		answer = nil
		Remotes.get("OpenCase"):FireServer(caseId, method, id, count)
		local asked = os.clock()
		while answer == nil and os.clock() - asked < ANSWER_WAIT do task.wait() end
		local got = answer :: any
		if got and got.openings then
			listening:Disconnect()
			return got.openings, nil
		end
		problem = if got then got.problem else "NoAnswer"
		if problem ~= "NotSaved" and problem ~= "NoAnswer" then break end
		task.wait(1)
	end
	listening:Disconnect()
	return nil, problem
end

---------------------------------------------------------------- the menu

local function showCase(caseId: string)
	Stage.clear()
	if not Stage.showCase(Cases.Cases[caseId].Model) then return end
	Stage.browse, Stage.free = true, true
	local colors = CaseBox.colors()
	Stage.setColor(colors[1], colors[2])
	Stage.shot.glow = 0.25
	also(function() -- a small hop when it arrives
		play(0.35, function(u) CaseBox.pose.height = 0.5 * (1 - u) * math.cos(u * 6) end)
	end)
end

-- From the HUD and the K key. caseId: the case to show, otherwise the last one.
function CaseController.openMenu(caseId: string?)
	if gui == nil or (player.PlayerGui :: any).Loadout.Menu.Visible then return end
	enter("Menu")
	if caseId and caseId ~= CaseMenu.case then CaseMenu.choose(caseId) else showCase(CaseMenu.case) end
end

-- One case the player owns, with everything.
local function openOne(caseId: string)
	enter("Case")
	fromMenu = true
	result:SetAttribute("Used", nil)
	chances = CaseOdds.chances(caseId)
	also(function()
		local openings: { any }?, problem: string?, answered = nil, nil, false
		also(function()
			openings, problem = request(caseId, "Owned", 1)
			answered = true
		end)
		if not openCase(Cases.Cases[caseId].Model, function(): boolean?
			if answered then return openings ~= nil end
			return nil
		end) then
			warn(`[CaseController] not opened: {problem}`)
			CaseController.openMenu()
			CaseMenu.say("That didn't work. Try again")
			return
		end
		local opening = (openings :: { any })[1]
		reveal(opening, spin(opening.skin), nil)
	end)
end

-- Several at once. The menu, or the last reels, stay on screen until the server has answered.
local function openSeveral(caseId: string, count: number)
	if asking then return end
	asking = true
	CaseMenu.wait(true)
	task.spawn(function()
		local openings, problem = request(caseId, "Owned", count)
		asking = false
		CaseMenu.wait(false)
		if mode ~= "Menu" and mode ~= "Reels" then return end -- closed meanwhile; the rewards are saved
		if openings == nil then
			warn(`[CaseController] not opened: {problem}`)
			CaseController.openMenu()
			CaseMenu.say("That didn't work. Try again")
			return
		end
		enter("Reels")
		chances = CaseOdds.chances(caseId)
		also(function()
			CaseReels.play(Cases.Cases[caseId].DisplayName, openings, anySkin, function() return skipped end, function(rarity: string, power: number)
				local colors = CaseCards.colors(rarity)
				Stage.setColor(colors[1], colors[2])
				CaseSounds.win(power)
				also(function()
					play(0.4, function(u) Stage.shot.rays, Stage.shot.glow = 0.7 * u, 0.6 * u end)
				end)
			end)
			CaseReels.offerAgain(count, CaseMenu.owned(caseId) >= count)
			finished = true
			setSkip(false)
		end)
	end)
end

local function leave()
	if mode == "Reels" or (mode == "Case" and fromMenu) then CaseController.openMenu() else enter("") end
end

-- Studio only: show one opening without winning anything.
local function preview(rarity: string, which: number)
	enter("Case")
	fromMenu = false
	result:SetAttribute("Used", nil)
	chances = CaseOdds.chances(CASE)
	for _, entry in chances do
		if entry.rarity == rarity then
			also(function()
				local skins: { string } = {}
				for i = 0, FIRST + ROLL + 4 do
					skins[i] = if i == FIRST + ROLL then entry.skin else anySkin()
					if i < FIRST + ROLL - 4 then continue end
					local card = newCard(skins[i])
					card.Position = UDim2.fromScale(i * STEP, card.Position.Y.Scale)
					card.Parent = strip
				end
				strip.Position = UDim2.fromScale(0.5 - CARD / 2 - (FIRST + ROLL) * STEP, 0)
				task.wait(0.4)
				reveal({ skin = entry.skin, rarity = rarity, duplicate = which == 2, stars = Cases.DuplicateStars[rarity] or 0 }, skins, which)
			end)
			return
		end
	end
end
CaseController.preview = preview

-- Studio only: a whole opening with another case's model and a made-up reward.
local function previewCase(look: string)
	enter("Case")
	fromMenu = false
	result:SetAttribute("Used", nil)
	chances = CaseOdds.chances(CASE)
	also(function()
		openCase(look, function() return true end)
		local skin = anySkin()
		reveal({ skin = skin, rarity = CaseOdds.rarity(skin), duplicate = false, stars = 0 }, spin(skin), nil)
	end)
end
CaseController.previewCase = previewCase

---------------------------------------------------------------- start

local function buildInput()
	local K = Enum.KeyCode
	menuInput = Instance.new("InputContext")
	menuInput.Name, menuInput.Priority, menuInput.Sink, menuInput.Enabled = "CaseMenu", 5100, true, false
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
	action("Block", Enum.InputActionType.Bool, {
		K.W, K.A, K.S, K.D, K.Up, K.Down, K.Left, K.Right, K.Space, K.LeftControl, K.LeftShift, K.Q, K.E, K.C, K.L, K.N, K.V, K.MouseLeftButton, K.ButtonR2, K.ButtonL2,
	})
	action("Back", Enum.InputActionType.Bool, { OPEN_KEY }).Pressed:Connect(function() if mode == "Menu" then leave() end end)
	action("Skip", Enum.InputActionType.Bool, { K.Space, K.ButtonA }).Pressed:Connect(function() skipped = true end)
	action("Close", Enum.InputActionType.Bool, { K.ButtonB }).Pressed:Connect(function() if finished or mode == "Menu" then leave() end end)
	action("Turn", Enum.InputActionType.Direction2D, { K.Thumbstick2 }).StateChanged:Connect(function(value: any) stick = value end)
	menuInput.Parent = ReplicatedStorage

	local always = Instance.new("InputContext")
	always.Name = "CaseMenuKey"
	local toggle, key = Instance.new("InputAction"), Instance.new("InputBinding")
	toggle.Name, toggle.Type, key.KeyCode = "Open", Enum.InputActionType.Bool, OPEN_KEY
	key.Parent, toggle.Parent, always.Parent = toggle, always, ReplicatedStorage
	toggle.Pressed:Connect(function() if mode == "" and inLobby() then CaseController.openMenu() end end)
end

local function buildDragging()
	local last = Vector2.zero
	local function begin(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			skipped = true
			if not Stage.free then return end
			dragging, last, Stage.spin = input, Vector2.new(input.Position.X, input.Position.Y), 0
			result.Hint.Visible, gui.Browse.Canvas.Hint.Visible = false, false
		end
	end
	menu.Drag.InputBegan:Connect(begin)
	gui.Browse.Drag.InputBegan:Connect(begin)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local drag = dragging
		if drag == nil or not (input == drag or (input.UserInputType == Enum.UserInputType.MouseMovement and drag.UserInputType == Enum.UserInputType.MouseButton1)) then return end
		local now = Vector2.new(input.Position.X, input.Position.Y)
		local moved = (now - last) * DRAG_SPEED * 900 / workspace.CurrentCamera.ViewportSize.Y
		last = now
		Stage.touch()
		Stage.yaw -= moved.X
		Stage.pitch -= moved.Y
		Stage.spin = math.clamp(-moved.X * 30, -6, 6) -- keeps turning a little after letting go
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == dragging then dragging = nil end
	end)
end

local function render(dt: number)
	if testBar then testBar.Enabled = mode ~= "Menu" and mode ~= "Reels" end
	if mode == "" then return end
	for _, name in HIDE do
		local other = player.PlayerGui:FindFirstChild(name)
		if other and other:IsA("ScreenGui") and other.Enabled then
			other.Enabled = false
			if not table.find(hidden, other) then table.insert(hidden, other) end
		end
	end
	if Stage.free and stick.Magnitude > 0.15 then
		Stage.yaw -= stick.X * STICK_SPEED * dt
		Stage.pitch += stick.Y * STICK_SPEED * dt
		Stage.touch()
	end
	if dragging then Stage.spin = 0 end
	if GuiService.SelectedObject == nil and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		if mode == "Menu" then CaseMenu.focus()
		elseif mode == "Reels" and finished then GuiService.SelectedObject = gui.Reels.Canvas.Done
		elseif mode == "Case" and finished and result.Equip.Visible then GuiService.SelectedObject = result.Equip end
	end
	if mode == "Case" then Stage.step(dt, menu, canvas.Preview) else Stage.step(dt, gui.Browse, gui.Browse.Canvas.Preview) end
	if mode == "Case" and CaseBox.shown() then -- the wheel sits on the screen inside the case
		local size = Stage.screenWidth / canvas.AbsoluteSize.X * ON_SCREEN
		wheel.Scale.Scale = size + (1 - size) * CaseBox.pose.through
		wheel.GroupTransparency = 1 - clamp01((CaseBox.pose.dive - 0.55) / 0.35)
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
end

local function buildTestButtons()
	local bar = Instance.new("ScreenGui")
	bar.Name, bar.DisplayOrder, bar.ResetOnSpawn = "CaseTestButtons", 40, false
	local turn: { [string]: number } = {}
	for i, name in { "Give", "Rare", "Epic", "Legendary", "Cases", "Forget", "Bots 7", "No bots", "Paths" } do
		local button = Instance.new("TextButton")
		button.Text, button.Name, button.TextScaled, button.Font = name, name, true, Enum.Font.FredokaOne
		button.Position, button.Size = UDim2.new(0, 12, 0.3, (i - 1) * 30), UDim2.fromOffset(92, 26) -- left side, clear of the player list and kill feed
		button.BackgroundColor3, button.TextColor3 = Color3.fromHex("6b3716"), Color3.new(1, 1, 1)
		local round = Instance.new("UICorner")
		round.Parent = button
		button.Activated:Connect(function()
			if name == "Give" then
				Remotes.get("GiveCases"):FireServer()
			elseif name == "Forget" then
				Remotes.get("ResetCases"):FireServer()
			elseif name == "Bots 7" or name == "No bots" or name == "Paths" then
				Remotes.get("SetBots"):FireServer(if name == "Bots 7" then 7 elseif name == "No bots" then 0 else name)
			elseif name == "Cases" then
				local looks = (ReplicatedStorage :: any).Assets.Cases:GetChildren()
				table.sort(looks, function(a, b) return a.Name < b.Name end)
				turn[name] = (turn[name] or 0) % #looks + 1
				previewCase(looks[turn[name]].Name)
			else
				turn[name] = (turn[name] or 0) % #Openings.tiers[name] + 1
				preview(name, turn[name])
			end
		end)
		button.Parent = bar
	end
	bar.Parent = player.PlayerGui
	testBar = bar
end

function CaseController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("Cases")
	menu = gui:WaitForChild("Menu")
	canvas = menu:WaitForChild("Canvas")
	wheel, result = canvas:WaitForChild("Wheel"), canvas:WaitForChild("Result")
	strip = wheel:WaitForChild("Window"):WaitForChild("Strip")
	homes[wheel.Bullet] = wheel.Bullet.Position
	Stage.build(gui)
	CaseSounds.build(gui)
	buildInput()
	buildDragging()
	CaseMenu.build(gui, {
		choose = showCase,
		open = function(caseId: string, count: number) if asking then return elseif count > 1 then openSeveral(caseId, count) else openOne(caseId) end end,
		close = leave,
	})
	CaseReels.build(gui)
	Remotes.get("CaseState").OnClientEvent:Connect(CaseMenu.setState)
	buttonFx(gui.Reels.Canvas.Skip, function() skipped = true end)
	buttonFx(gui.Reels.Canvas.Done, leave)
	buttonFx(gui.Reels.Canvas.Again, function() openSeveral(CaseMenu.case, CaseMenu.count) end)
	buttonFx(result.Done, leave)
	buttonFx(result.Fire, function()
		result:SetAttribute("Used", true)
		demo()
	end)
	buttonFx(result.Equip, function() Remotes.get("Equip"):FireServer("Revolvers", shownSkin) end)
	player:GetAttributeChangedSignal("EquippedRevolvers"):Connect(refreshEquip)
	if RunService:IsStudio() then buildTestButtons() end
	-- After CameraController (+1), before the skins' moving parts (+4).
	RunService:BindToRenderStep("Cases", Enum.RenderPriority.Camera.Value + 3, render)

	local far = Instance.new("ImageLabel")
	far.Image = gui.Templates.Backdrop.Image.Image
	local pictures: { Instance } = { far, gui }
	for _, case in (ReplicatedStorage :: any).Assets.Cases:GetChildren() do
		local icon = Instance.new("ImageLabel")
		icon.Image = case:GetAttribute("Icon") or ""
		table.insert(pictures, icon)
		table.insert(pictures, case)
	end
	for _, case in Cases.Cases do
		for _, skin in case.Skins do
			local picture = Instance.new("ImageLabel")
			picture.Image = CaseCards.model(skin):GetAttribute("Icon") or ""
			table.insert(pictures, picture)
		end
	end
	ContentProvider:PreloadAsync(pictures)
end

return CaseController
