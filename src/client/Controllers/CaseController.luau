--!strict
-- Opening a case (UI and code: adamtoal). Drives the hand-built StarterGui.Cases; the look lives there.
--   open -> the server picks and SAVES the reward (CaseService) while the case drops in (Ui/CaseBox) -> it opens, the
--   camera pushes into the screen inside it (a click skips to there) -> on that screen the wheel spins and lands on it -> one of the
--   openings for its rarity (Ui/CaseOpenings) -> the real gun to turn and fire (Ui/CaseStage), Equip and Done.
-- The wheel only shows the server's answer. The other cards on it are drawn with the case's real odds, so rare skins
-- never roll past more often than they should.
-- STUDIO ONLY for now: there is no shop yet. Small test buttons at the bottom left:
--   Open = a real opening. Rare / Epic / Legendary = look at that tier's openings in turn; nothing is won or saved.
--   Cases = the next case model with a made-up reward; nothing is won or saved.
--   Forget = the server forgets every skin won from cases.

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
local Stage = require(Ui:WaitForChild("CaseStage") :: ModuleScript) :: any

local CASE = "Outlaw"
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
local HIDE = { "Scoreboard", "Crosshair", "KillEffects", "KillFeed", "Loadout", "MapVote", "EliminatedBy" }

local RARITY: { [string]: { Color3 } } = { -- light, middle, dark; the same as in the Loadout menu
	Common = { Color3.fromHex("b9c6d2"), Color3.fromHex("7f90a1"), Color3.fromHex("4d5b69") },
	Rare = { Color3.fromHex("5cc8ff"), Color3.fromHex("1b86ea"), Color3.fromHex("0b4a9c") },
	Epic = { Color3.fromHex("c98bff"), Color3.fromHex("8a3be0"), Color3.fromHex("4a1690") },
	Legendary = { Color3.fromHex("ffd257"), Color3.fromHex("f59a0c"), Color3.fromHex("a34d00") },
	Mythic = { Color3.fromHex("ff7d5e"), Color3.fromHex("dd2a2a"), Color3.fromHex("7d0d18") },
}

local CaseController = {}

local player = Players.LocalPlayer
local random = Random.new()
local gui: any, menu: any, canvas: any, wheel: any, result: any, strip: any
local menuInput: InputContext
local isOpen = false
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

local function skinModel(skin: string): Model
	return (ReplicatedStorage :: any).Assets.Revolvers[skin]
end

local function gradient(rarity: string): ColorSequence
	local c = RARITY[rarity] or RARITY.Common
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, c[1]), ColorSequenceKeypoint.new(0.62, c[2]), ColorSequenceKeypoint.new(1, c[3]) })
end

local function displayName(skin: string): string
	return (skinModel(skin):GetAttribute("DisplayName") or skin) :: string
end

local function dress(card: any, skin: string)
	local rarity = CaseOdds.rarity(skin) or "Common"
	card.UIGradient.Color = gradient(rarity)
	card.Label.Text, card.Rarity.Text = displayName(skin), rarity
	card.Rarity.TextColor3 = (RARITY[rarity] or RARITY.Common)[1]:Lerp(Color3.new(1, 1, 1), 0.55)
	card.Icon.Image = skinModel(skin):GetAttribute("Icon") or ""
end

local function newCard(skin: string): any
	local card = gui.Templates.Card:Clone()
	card.Visible = true
	dress(card, skin)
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
	finished, demoing, dragging, skipped = false, false, nil, false;
	(menuInput :: any).Skip.Enabled = true
end

local function setOpen(open: boolean)
	if open == isOpen then return end
	isOpen = open
	cancelAll()
	resetScreen()
	Stage.setOpen(open)
	menu.Visible, menuInput.Enabled = open, open
	GuiService.TouchControlsEnabled = not open
	GuiService.SelectedObject = nil
	if not open then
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
	shownSkin, finished = skin, true;
	(menuInput :: any).Skip.Enabled = false -- A presses the buttons from here on
	Stage.free = true
	Stage.touch()
	for _, name in { "Tags", "ItemName" } do -- a label that was hidden shows its old text for one frame; a new one doesn't
		local old = result[name]
		old:Clone().Parent = result
		old:Destroy()
	end
	local tags = result.Tags
	tags.Rarity.Label.Text, tags.Rarity.UIGradient.Color = rarity, gradient(rarity)
	tags.New.Visible, tags.Duplicate.Visible = not opening.duplicate, opening.duplicate
	tags.Duplicate.Stars.Text = "+" .. opening.stars
	result.ItemName.Text = displayName(skin)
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
	local tones = RARITY[rarity] or RARITY.Common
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
		play = play, also = also, wait = task.wait, stage = Stage, color = color, skin = opening.skin, template = skinModel(opening.skin),
		sound = CaseSounds, wheel = wheel, card = won, bullet = wheel.Bullet, bulletX = bullet.X.Scale, bulletY = bullet.Y.Scale, strip = strip, fx = menu.Canvas.Fx,
		newCard = newCard, dress = dress, anySkin = anySkin, flash = flash,
		skinAt = function(offset: number) return skins[FIRST + ROLL + offset] end,
		hit = function(power: number) hit(color, power) end,
		veil = function(amount: number) menu.Dim.BackgroundTransparency = 1 - 0.55 * amount end,
		bars = function(size: number) menu.BarTop.Size, menu.BarBottom.Size = UDim2.fromScale(1, size), UDim2.fromScale(1, size) end,
	})
	showResult(opening)
end

---------------------------------------------------------------- asking the server

-- The saved opening, or nil and why not. A failed save is asked for again with the same ID, which can't win twice.
local function request(caseId: string, method: string): (any, string?)
	local id = HttpService:GenerateGUID(false)
	local answer: { any }? = nil
	local listening = Remotes.get("CaseOpened").OnClientEvent:Connect(function(requestId: string, opening: any, problem: string?)
		if requestId == id then answer = { opening = opening, problem = problem } :: any end
	end)
	local problem = "NoAnswer"
	for _ = 1, 3 do
		answer = nil
		Remotes.get("OpenCase"):FireServer(caseId, method, id)
		local asked = os.clock()
		while answer == nil and os.clock() - asked < ANSWER_WAIT do task.wait() end
		local got = answer :: any
		if got and got.opening then
			listening:Disconnect()
			return got.opening, nil
		end
		problem = if got then got.problem else "NoAnswer"
		if problem ~= "NotSaved" and problem ~= "NoAnswer" then break end
		task.wait(1)
	end
	listening:Disconnect()
	return nil, problem
end

function CaseController.open(caseId: string, method: string)
	if isOpen or (player.PlayerGui :: any).Loadout.Menu.Visible then return end
	setOpen(true)
	result:SetAttribute("Used", nil)
	chances = CaseOdds.chances(caseId)
	also(function()
		local opening: any, problem: string?, answered = nil, nil, false
		also(function()
			opening, problem = request(caseId, method)
			answered = true
		end)
		if not openCase(Cases.Cases[caseId].Model, function(): boolean?
			if answered then return opening ~= nil end
			return nil
		end) then
			warn(`[CaseController] not opened: {problem}`)
			setOpen(false)
			return
		end
		reveal(opening, spin(opening.skin), nil)
	end)
end

-- Studio only: show one opening without winning anything.
local function preview(rarity: string, which: number)
	if isOpen then setOpen(false) end
	setOpen(true)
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
	if isOpen then setOpen(false) end
	setOpen(true)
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
		K.W, K.A, K.S, K.D, K.Up, K.Down, K.Left, K.Right, K.LeftControl, K.LeftShift, K.Q, K.E, K.C, K.L, K.N, K.V, K.MouseLeftButton, K.ButtonR2, K.ButtonL2,
	})
	action("Skip", Enum.InputActionType.Bool, { K.Space, K.ButtonA }).Pressed:Connect(function() skipped = true end)
	action("Close", Enum.InputActionType.Bool, { K.ButtonB }).Pressed:Connect(function() if finished then setOpen(false) end end)
	action("Turn", Enum.InputActionType.Direction2D, { K.Thumbstick2 }).StateChanged:Connect(function(value: any) stick = value end)
	menuInput.Parent = ReplicatedStorage
end

local function buildDragging()
	local last = Vector2.zero
	menu.Drag.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			skipped = true
			if not finished then return end
			dragging, last, Stage.spin = input, Vector2.new(input.Position.X, input.Position.Y), 0
			result.Hint.Visible = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local drag = dragging
		if drag == nil or not (input == drag or (input.UserInputType == Enum.UserInputType.MouseMovement and drag.UserInputType == Enum.UserInputType.MouseButton1)) then return end
		local now = Vector2.new(input.Position.X, input.Position.Y)
		local moved = (now - last) * DRAG_SPEED * 900 / menu.AbsoluteSize.Y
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
	if not isOpen then return end
	for _, name in HIDE do
		local other = player.PlayerGui:FindFirstChild(name)
		if other and other:IsA("ScreenGui") and other.Enabled then
			other.Enabled = false
			if not table.find(hidden, other) then table.insert(hidden, other) end
		end
	end
	if finished and stick.Magnitude > 0.15 then
		Stage.yaw -= stick.X * STICK_SPEED * dt
		Stage.pitch += stick.Y * STICK_SPEED * dt
		Stage.touch()
	end
	if dragging then Stage.spin = 0 end
	if finished and result.Equip.Visible and GuiService.SelectedObject == nil and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = result.Equip
	end
	Stage.step(dt, menu, canvas.Preview)
	if CaseBox.shown() then -- the wheel sits on the screen inside the case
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
	for i, name in { "Open", "Rare", "Epic", "Legendary", "Cases", "Forget" } do
		local button = Instance.new("TextButton")
		button.Text, button.Name, button.TextScaled, button.Font = name, name, true, Enum.Font.FredokaOne
		button.Position, button.Size = UDim2.new(0, 12 + (i - 1) * 98, 1, -44), UDim2.fromOffset(92, 32)
		button.BackgroundColor3, button.TextColor3 = Color3.fromHex("6b3716"), Color3.new(1, 1, 1)
		local round = Instance.new("UICorner")
		round.Parent = button
		button.Activated:Connect(function()
			if name == "Open" then
				CaseController.open(CASE, "Stars")
			elseif name == "Forget" then
				Remotes.get("ResetCases"):FireServer()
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
end

function CaseController.start()
	if not RunService:IsStudio() then return end -- until there is a shop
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
	buttonFx(result.Done, function() setOpen(false) end)
	buttonFx(result.Fire, function()
		result:SetAttribute("Used", true)
		demo()
	end)
	buttonFx(result.Equip, function() Remotes.get("Equip"):FireServer("Revolvers", shownSkin) end)
	player:GetAttributeChangedSignal("EquippedRevolvers"):Connect(refreshEquip)
	-- After CameraController (+1), before the skins' moving parts (+4).
	RunService:BindToRenderStep("Cases", Enum.RenderPriority.Camera.Value + 3, render)
	buildTestButtons()

	local far = Instance.new("ImageLabel")
	far.Image = gui.Templates.Backdrop.Image.Image
	local pictures: { Instance } = { far, gui }
	for _, case in (ReplicatedStorage :: any).Assets.Cases:GetChildren() do table.insert(pictures, case) end
	for _, case in Cases.Cases do
		for _, skin in case.Skins do
			local picture = Instance.new("ImageLabel")
			picture.Image = skinModel(skin):GetAttribute("Icon") or ""
			table.insert(pictures, picture)
		end
	end
	ContentProvider:PreloadAsync(pictures)
end

return CaseController
