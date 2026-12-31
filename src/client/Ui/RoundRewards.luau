--!strict
-- What a round paid, under the board of the winner screen (UI: adamtoal): one line at a time counts up into the XP bar
-- and the Stars, and the badge pops when the level goes up. Drives StarterGui.WinnerScreen.Root.Board.Rewards.
-- Only shows it: the server (ProgressService) has already paid. Reads the player attributes XP, RoundKills, RoundKillXP, RoundKillStars, RoundBonus, RoundPlace, RoundQuestStars, RoundBountyXP and RoundFirstXP.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progress = require(Shared:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any
local vipTimes = require(Shared:WaitForChild("Vip") :: ModuleScript) :: any
local Standings = require(Shared:WaitForChild("Standings") :: ModuleScript)
local UiSoundsConfig = require(Shared.Config:WaitForChild("UiSounds") :: ModuleScript) :: any
local UiSounds = require(script.Parent:WaitForChild("UiSounds") :: ModuleScript) :: any
local Juice = require(script.Parent:WaitForChild("Juice") :: ModuleScript) :: any
local progressBar = require(script.Parent:WaitForChild("ProgressBar") :: ModuleScript) :: any
local Levels = require(Shared:WaitForChild("Levels") :: ModuleScript) :: any

local ENTER, ENTER_TIME = 1.45, 0.4 -- seconds after the screen opens the panel slides in, and how long that takes
local FIRST, STEP, COUNT = 2, 0.75, 0.55 -- when the first line starts, from one line to the next, and how long each counts
local LEVEL_UP_TIME = 0.7 -- seconds "Level up!" stays when more lines follow
local XP_COLOR = "#a8f56b"
local WHITE, GOLD = Color3.new(1, 1, 1), Color3.fromHex("ffd75a")

type Line = { text: string, xp: number, stars: number }

local RoundRewards = {}

-- What the round paid this player, or nil when it paid nothing or their data isn't loaded.
function RoundRewards.lines(): { Line }?
	local me = Players.LocalPlayer
	if me:GetAttribute("XP") == nil then return nil end
	local kills = (me:GetAttribute("RoundKills") or 0) :: number
	local bonus = me:GetAttribute("RoundBonus")
	local quests = (me:GetAttribute("RoundQuestStars") or 0) :: number
	local lines: { Line } = {}
	local times = vipTimes(me)
	local function add(text: string, xp: number, stars: number)
		table.insert(lines, { text = text, xp = xp, stars = stars })
	end
	if kills > 0 then add(if kills == 1 then "1 kill" else `{kills} kills`, (me:GetAttribute("RoundKillXP") or 0) :: number, (me:GetAttribute("RoundKillStars") or 0) :: number) end
	if bonus then add("Match played", Progress.MatchXP * times, Progress.MatchStars * times) end
	local paid = Progress.Places[me:GetAttribute("RoundPlace") or 0]
	local round = ReplicatedStorage:FindFirstChild("Round")
	local shared = round ~= nil and round:GetAttribute("Winner") == "Draw" and Standings.place(me) == 1 -- paid as second
	if paid then add(if shared then "Draw" else paid.Text, paid.XP * times, paid.Stars * times) elseif bonus == "Win" then add("Win bonus", Progress.WinXP * times, Progress.WinStars * times) end
	if quests > 0 then add("Daily quest", 0, quests) end
	local bounty = (me:GetAttribute("RoundBountyXP") or 0) :: number
	if bounty > 0 then add("Weekly bounty", bounty, 0) end
	local first = (me:GetAttribute("RoundFirstXP") or 0) :: number
	if first > 0 then add("First match bonus", first, 0) end
	return if #lines > 0 then lines else nil
end

local function out(x: number): number
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end

-- 0 to 1 with a small overshoot.
local function snap(x: number): number
	x = math.clamp(x, 0, 1) - 1
	return 1 + 2.2 * x ^ 3 + 1.2 * x ^ 2
end

-- Plays the count on the panel. Returns what stops it.
function RoundRewards.play(panel: any, lines: { Line }): () -> ()
	local badges = StarterGui.Scoreboard.Templates
	local total, stars = 0, 0
	for _, line in lines do total += line.xp end
	local before = math.max((Players.LocalPlayer:GetAttribute("XP") :: number) - total, 0)
	local lastLevel = Levels.of(before)
	local levelUpAt = -math.huge
	local badgeLevel, badgeAt = lastLevel, -math.huge -- the badge changes when the bar has burst up into it
	local heard = 0 -- the last line that had its sound
	local rest = panel.Position
	local started = os.clock()

	local function draw()
		local t = os.clock() - started
		panel.Position = rest + UDim2.fromScale(1.2 * (1 - snap((t - ENTER) / ENTER_TIME)), 0)

		local xp, current = 0, 0
		stars = 0
		for i, line in lines do
			local since = t - FIRST - (i - 1) * STEP
			local part = out(since / COUNT)
			xp += line.xp * part
			stars += line.stars * part
			if since >= 0 then current = i end
		end
		local level, into, needed = Levels.of(before + math.round(xp))
		if level > lastLevel then
			lastLevel, levelUpAt = level, t
			UiSounds.play("LevelUp")
			Juice.overflow(panel.Bar, panel.Badge, function() badgeLevel, badgeAt = level, os.clock() - started end)
		end
		if current > heard then
			heard = current
			UiSounds.play("XP", UiSoundsConfig.XPSteps[math.min(current, #UiSoundsConfig.XPSteps)])
		end
		local up = t - levelUpAt -- seconds since the level went up; huge when it didn't
		local done = t > FIRST + #lines * STEP

		local tier = 1
		for i, from in Progress.LevelTiers do
			if badgeLevel >= from then tier = i end
		end
		panel.Badge.Image = badges:GetAttribute("Level" .. tier)
		panel.Badge.Label.Text = tostring(badgeLevel)
		local burst = t - badgeAt
		panel.Badge.UIScale.Scale = 1 + 0.5 * math.exp(-5 * burst) * math.cos(9 * math.min(burst, 10))
		panel.Glow.ImageTransparency = 1 - math.clamp(1.25 - 0.62 * burst, 0, 1)
		progressBar(panel.Bar.Fill, into / needed)
		panel.Bar.Flash.BackgroundTransparency = 1 - math.clamp(0.85 - 2.6 * up, 0, 1)
		panel.Bar.Label.Text = `{into} / {needed} XP`
		panel.Stars.Text = `+{math.round(stars)}`
		local beat = if current > 0 then math.exp(-7 * (t - FIRST - (current - 1) * STEP)) else 0
		panel.Coin.UIScale.Scale = 1 + 0.25 * beat

		local why, line = panel.Why, lines[math.max(current, 1)]
		local levelUp = up < LEVEL_UP_TIME or (done and up < math.huge)
		why.TextColor3 = if levelUp then GOLD else WHITE
		why.Text = if levelUp then "Level up!"
			elseif current == 0 then ""
			elseif done then `+{total} XP`
			elseif line.xp > 0 then `{line.text}  <font color="{XP_COLOR}">+{line.xp} XP</font>`
			else line.text
	end

	draw()
	panel.Visible = true
	local connection = RunService.RenderStepped:Connect(draw)
	return function()
		connection:Disconnect()
		panel.Visible, panel.Position = false, rest
	end
end

return RoundRewards
