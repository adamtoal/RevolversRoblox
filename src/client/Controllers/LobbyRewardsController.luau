--!strict
-- Back in the lobby: a sign comes up behind the menu buttons with everything that was earned since the player was last here, and hands it over
-- by itself (UI: adamtoal). It is as wide as what is on it, and stays away when there is nothing. Drives StarterGui.LobbyRewards; the look and sizes live there.
-- Only shows it: the server has already paid. HudController calls update ten times a second. While something waits, the counter, the red
-- number on Cases and the level on Rewards still say what they did before. A menu puts the sign away; it comes back after it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AllMotion = require(Shared:WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any
local Levels = require(Shared:WaitForChild("Levels") :: ModuleScript) :: any
local Progress = require(Shared.Config:WaitForChild("Progress") :: ModuleScript) :: any
local Quests = require(Shared:WaitForChild("Quests") :: ModuleScript)
local UiSoundsConfig = require(Shared.Config:WaitForChild("UiSounds") :: ModuleScript) :: any
local Juice = require(Client:WaitForChild("Ui"):WaitForChild("Juice") :: ModuleScript) :: any
local Metal = require(Client.Ui:WaitForChild("Metal") :: ModuleScript) :: any
local StarsMoment = require(Client.Ui:WaitForChild("StarsMoment") :: ModuleScript) :: any
local UiSounds = require(Client.Ui:WaitForChild("UiSounds") :: ModuleScript) :: any
local progressBar = require(Client.Ui:WaitForChild("ProgressBar") :: ModuleScript) :: any
local inLobby = require(Client.Ui:WaitForChild("InLobby") :: ModuleScript) :: any
local BountyController = require(script.Parent:WaitForChild("BountyController") :: ModuleScript) :: any
local LevelRewardsController = require(script.Parent:WaitForChild("LevelRewardsController") :: ModuleScript) :: any

local Config = AllMotion.LobbyRewards
local GREEN = Color3.fromHex("a8f04e")

type Card = { kind: string, picture: string, amount: string, note: string, stars: number, face: ColorSequence?, count: number } -- kind: Item, Case, Stars or XP
type Gain = { from: number, to: number, match: number, quests: number, questStars: number, bounties: { Card }, levels: { any } } -- from, to: all the player's XP

local LobbyRewardsController = {}
local finished = Instance.new("BindableEvent")
LobbyRewardsController.finished = finished.Event -- the sign has gone

local player = Players.LocalPlayer
local gui: any, sign: any
local seen: { xp: number, stars: number }? = nil -- as of the last time in the lobby; nil until the player's data has loaded
local questDone: { [string]: boolean } = {} -- by day or week, and Id
local away = false
local waiting: Gain? = nil -- not handed over yet
local thread: thread? = nil -- while the sign is up
local cards: { any } = {}
local held = 0 -- Stars the counter doesn't show yet
local casesHeld = 0

local function commas(n: number): string
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function xpNow(): number return (player:GetAttribute("XP") or 0) :: number end

---------------------------------------------------------------- what was earned

-- The quests and bounties finished since the last look.
local function findQuests(): (number, number, { Card })
	local count, stars, bounties = 0, 0, {}
	local function isNew(key: string, done: boolean): boolean
		local new = done and not questDone[key]
		questDone[key] = done
		return new
	end
	local day, quests, questCounts = Quests.readDaily(player)
	for i, quest in quests do
		if isNew(`Day{day}{quest.Id}`, (questCounts[i] or 0) >= quest.Goal) then
			count += 1
			stars += quest.Stars
		end
	end
	local week, weekly, counts = Quests.readWeekly(player)
	for i, bounty in weekly do
		if isNew(`Week{week}{bounty.Id}`, (counts[i] or 0) >= bounty.Goal) then
			table.insert(bounties, { kind = "XP", picture = BountyController.picture(bounty), amount = `+{commas(bounty.XP)} XP`, note = "Weekly bounty", stars = 0, count = 1 })
		end
	end
	return count, stars, bounties
end

local function look()
	if player:GetAttribute("Level") == nil then return end
	local xp, stars = xpNow(), (player:GetAttribute("Stars") or 0) :: number
	local before = seen
	if before == nil then -- just joined: only remembers
		findQuests()
		seen = { xp = xp, stars = stars }
		return
	elseif not inLobby() then
		away = true
		return
	end
	-- Stars alone, while standing here, were bought or claimed: Ui/StarsMoment shows those.
	if xp > before.xp or (away and stars > before.stars) then
		local count, questStars, bounties = findQuests()
		local rewards = LevelRewardsController.levelUp(Levels.of(before.xp), Levels.of(xp))
		local levelStars = 0
		for _, reward in rewards do levelStars += reward.stars or 0 end
		local gain = waiting or { from = before.xp, to = xp, match = 0, quests = 0, questStars = 0, bounties = {}, levels = {} } :: Gain
		gain.to = xp
		gain.match += math.max(stars - before.stars - questStars - levelStars, 0)
		gain.quests += count
		gain.questStars += questStars
		table.move(bounties, 1, #bounties, #gain.bounties + 1, gain.bounties)
		table.move(rewards, 1, #rewards, #gain.levels + 1, gain.levels)
		waiting = gain
	else
		findQuests()
	end
	away, seen = false, { xp = xp, stars = stars }
end

-- The best first; the same kind together on one card.
local function listOf(gain: Gain): { Card }
	local items: { Card }, stars: { Card } = {}, {}
	local coin = StarterGui.LobbyRewards:GetAttribute("Stars") :: string
	local function pay(amount: number, note: string)
		if amount > 0 then table.insert(stars, { kind = "Stars", picture = coin, amount = "+" .. commas(amount), note = note, stars = amount, count = 1 }) end
	end
	local cases: { [string]: Card } = {}
	local levelStars, starLevels, lastLevel = 0, 0, 0
	for _, reward in gain.levels do
		if reward.stars then
			levelStars += reward.stars
			starLevels += 1
			lastLevel = reward.level
		elseif reward.case and cases[reward.case] then
			local card = cases[reward.case]
			card.count += 1
			card.note = `x{card.count}`
		else
			local card: Card = { kind = if reward.case then "Case" else "Item", picture = reward.picture, amount = reward.name, note = `Level {reward.level}`, stars = 0, face = reward.face, count = 1 }
			if reward.case then cases[reward.case] = card end
			table.insert(items, card)
		end
	end
	pay(gain.match, "Match")
	pay(gain.questStars, if gain.quests > 1 then "Daily quests" else "Daily quest")
	pay(levelStars, if starLevels > 1 then "Level rewards" else `Level {lastLevel}`)
	table.move(gain.bounties, 1, #gain.bounties, #items + 1, items)
	if #items + #stars > Config.Most then -- too wide: all Stars on one card
		table.clear(stars)
		pay(gain.match + gain.questStars + levelStars, "Stars")
	end
	-- ponytail: more than that takes several levels with items at once; what falls off is still given, and new items show in their own moment
	while #items + #stars > Config.Most do table.remove(items) end
	table.move(stars, 1, #stars, #items + 1, items)
	return items
end

---------------------------------------------------------------- the sign

local function setBadge(level: number)
	local tier = 1
	for i, from in Progress.LevelTiers do if level >= from then tier = i end end
	sign.Badge.Image, sign.Badge.Label.Text = StarterGui.Scoreboard.Templates:GetAttribute("Level" .. tier), tostring(level)
end

local function setNext(level: number)
	local reward = LevelRewardsController.prizeAfter(level) -- the same as on the card in the HUD
	sign.Next.Text = if reward then `Next: {reward.name}` else ""
end

local function middle(object: GuiObject): Vector2 return object.AbsolutePosition + object.AbsoluteSize / 2 end

local function pop(object: any, time: number, big: number)
	object.UIScale.Scale = big
	TweenService:Create(object.UIScale, TweenInfo.new(time, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function build(list: { Card })
	local template = gui.Templates.Card
	local left, wide, gap = sign:GetAttribute("Cards") :: number, sign:GetAttribute("Card") :: number, sign:GetAttribute("Gap") :: number
	for i, about in list do
		local card = template:Clone()
		card.Name, card.Position = about.kind, UDim2.fromOffset(left + (i - 1) * (wide + gap), 18)
		card.Icon.Image, card.Amount.Text, card.Note.Text = about.picture, about.amount, about.note
		if about.face then card.Face.UIGradient.Color = about.face end
		if about.kind == "Item" or about.kind == "Case" then card.Icon.Size = template.Icon:GetAttribute("Big") else Metal.dress(card.Amount, if about.kind == "XP" then GREEN else "Gold") end
		card.Parent = sign
		cards[i] = card
	end
	local width = if #list == 0 then sign:GetAttribute("Bare") :: number else left + #list * (wide + gap) - gap + sign:GetAttribute("Edge") :: number
	sign.Size = UDim2.fromOffset(width, sign.Size.Y.Offset)
end

-- As big as the menu buttons, right above them, or above Play when that is there.
local function place(root: any)
	local scale = root.Bar.AbsoluteSize.Y / Config.BarTall
	sign.UIScale.Scale = math.min(scale, gui.AbsoluteSize.X * 0.96 / sign.Size.X.Offset)
	local under = if root.PlayRow.Play.Visible then root.PlayRow.Play else root.Bar
	sign.Position = UDim2.new(0.5, 0, 0, under.AbsolutePosition.Y - gui.AbsolutePosition.Y - Config.Above * scale)
end

local function countXP(gain: Gain)
	local level = Levels.of(gain.from)
	local function draw(xp: number): boolean
		local now, into, needed = Levels.of(xp)
		progressBar(sign.Bar.Fill, into / needed)
		sign.Bar.Label.Text = `{into} / {needed} XP`
		if now == level then return false end
		level = now
		return true
	end
	draw(gain.from)
	task.wait(Config.In)
	local began, last = os.clock(), false
	while not last do
		local u = math.min((os.clock() - began) / Config.Count, 1)
		last = u == 1
		if draw(math.round(gain.from + (gain.to - gain.from) * (1 - (1 - u) ^ 3))) then
			local new = level
			UiSounds.play("LevelUp")
			Juice.overflow(sign.Bar, sign.Badge, function()
				setBadge(new)
				setNext(new)
				pop(sign.Badge, 0.5, 1.4)
				if sign.Title.Text == "Level up!" then return end
				sign.Title.Text = "Level up!"
				Metal.dress(sign.Title, GREEN)
				Juice.bump(sign.Title)
			end)
		end
		RunService.RenderStepped:Wait()
	end
	if level > Levels.of(gain.from) then task.wait(AllMotion.OverflowTime) end
end

-- A card's reward goes to where it lives.
local function hand(card: any, about: Card, bar: any)
	local from = middle(card.Icon)
	if about.kind == "Stars" then
		held -= about.stars
		StarsMoment.pour(about.stars, from)
	else
		local button = if about.kind == "Case" then bar.Cases else if about.kind == "Item" then bar.Loadout else bar.Rewards
		local picture = card.Icon:Clone()
		local size = card.Icon.AbsoluteSize
		Juice.fly(picture, from, from - Vector2.new(0, Config.FlyHigh * Juice.unit()), button.Icon, 0, Config.FlyTime, size, button.Icon.AbsoluteSize.X * 0.8 / size.X, 8, function()
			if about.kind == "Case" then casesHeld = math.max(casesHeld - about.count, 0) end
			pop(button.Icon, 0.5, 1.4)
			Juice.sparksAt(button.Icon)
		end)
	end
	card.Visible = false
end

local function clear()
	Juice.rest(sign)
	sign.Visible = false
	for _, card in cards do
		Juice.rest(card)
		card:Destroy()
	end
	table.clear(cards)
	StarsMoment.hold(-held)
	held, casesHeld, thread = 0, 0, nil
end

local function show(gain: Gain, root: any)
	local list = listOf(gain)
	for _, about in list do
		held += about.stars
		if about.kind == "Case" then casesHeld += about.count end
	end
	StarsMoment.hold(held)
	setBadge((Levels.of(gain.from)))
	setNext((Levels.of(gain.from)))
	sign.Title.Text = if #list > 0 then "You got" else `+{commas(gain.to - gain.from)} XP`
	Metal.dress(sign.Title, if #list > 0 then "Gold" else GREEN)
	build(list)
	place(root)
	thread = task.spawn(function()
		task.wait(Config.Wait)
		place(root)
		sign.Visible = true
		local tall = gui.AbsoluteSize.Y + sign.AbsoluteSize.Y - sign.Position.Y.Offset -- all the way below the screen
		Juice.play(sign, Config.In, function(u)
			local x = u - 1
			return 0, tall * (1 - (1 + 2 * x ^ 3 + x ^ 2)), 1, 1, 0 -- a little too far, and back
		end)
		countXP(gain)
		for i, card in cards do
			card.Visible = true
			UiSounds.play("XP", UiSoundsConfig.XPSteps[math.min(i, #UiSoundsConfig.XPSteps)])
			Juice.play(card, Config.Pop, function(u)
				local x = u - 1
				local s = 0.4 + 0.6 * (1 + 2.7 * x ^ 3 + 1.7 * x ^ 2)
				return 0, 60 * (1 - u) ^ 2, s, s, 0
			end, 0, function() Juice.sweep(card.Face) end)
			task.wait(Config.Step)
		end
		task.wait(Config.Stay)
		for i, card in cards do
			hand(card, list[i], root.Bar)
			task.wait(Config.Step)
		end
		if Levels.of(gain.to) > Levels.of(gain.from) then pop(root.Bar.Rewards.Icon, 0.5, 1.5) end
		waiting = if waiting == gain then nil else waiting -- from here on the buttons show how it is
		task.wait(Config.Leave)
		Juice.play(sign, Config.Out, function(u) return 0, tall * u ^ 2.4, 1, 1, 0 end, 0, function() sign.Visible = false end)
		task.wait(Config.Out + Config.FlyTime) -- the last case may still be on its way
		clear()
		finished:Fire()
	end)
end

---------------------------------------------------------------- for the other screens

-- visible: the lobby HUD is on screen.
function LobbyRewardsController.update(visible: boolean, root: any)
	if gui == nil then return end
	look()
	if thread then
		if visible then return end
		task.cancel(thread)
		clear()
		if waiting == nil then finished:Fire() end -- it had been handed over
	elseif visible and waiting then
		show(waiting, root)
	end
end

-- True as long as there is something to show, also before the HUD is back.
function LobbyRewardsController.busy(): boolean
	return thread ~= nil or waiting ~= nil or (seen ~= nil and xpNow() > seen.xp)
end

-- The sign stands where the party's spots are.
function LobbyRewardsController.covers(): boolean return sign ~= nil and sign.Visible end

function LobbyRewardsController.casesHeld(): number return casesHeld end

-- The level as last told.
function LobbyRewardsController.level(): number
	return if waiting then (Levels.of(waiting.from)) else (player:GetAttribute("Level") or 1) :: number
end

-- The XP as last told.
function LobbyRewardsController.xp(): number
	return if waiting then waiting.from else xpNow()
end

function LobbyRewardsController.start()
	local new: any = player:WaitForChild("PlayerGui"):WaitForChild("LobbyRewards")
	sign = new:WaitForChild("Sign")
	new:WaitForChild("Templates"):WaitForChild("Card")
	gui = new
end

return LobbyRewardsController
