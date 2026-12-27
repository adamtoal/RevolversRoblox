--!strict
-- What a player sees when they eliminate someone (UI: adamtoal): a hitmarker with a ring, gold light at
-- the screen edges, warmer colours, a metal "da-ding", and the victim's name over a tiny cylinder that gains a round for every kill in a row.
-- What the kill paid (Stars and XP, Config/Progress) slams in next to the crosshair.
-- Who eliminated them is EliminatedByController's. Drives the hand-built StarterGui.KillEffects; the look lives there.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progress = require(Shared:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local CrosshairController = require(script.Parent:WaitForChild("CrosshairController") :: ModuleScript) :: any
local QuietShots = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("QuietShots") :: ModuleScript) :: any
local ShotSounds = require(ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Effects"):WaitForChild("ShotSounds") :: ModuleScript) :: any

local PHONE_HEIGHT, PHONE_SCALE = 560, 1.3
local FULL = 6 -- rounds in the cylinder
local HOLD, BIG_HOLD, FADE = 0.95, 1.2, 0.45 -- seconds the words stay, and take to fade
local GLOW_TIME, BIG_GLOW_TIME = 1.05, 1.4
local SPARKS, BIG_SPARKS = 10, 18
local REWARD_GAP, REWARD_ROOM = 0.057, 0.25 -- from the crosshair to the reward, and the width its text needs, in screen heights
local REWARD_AT, REWARD_STEP, REWARD_SLAM = 0.1, 0.09, 0.19 -- seconds: Stars land, then XP; how long each takes
local REWARD_HOLD, REWARD_FADE, REWARD_RISE = 0.92, 0.32, 0.019
local TEAMS: { [string]: any } = {
	Cowboys = { icon = "rbxassetid://96199143207068", color = Color3.fromRGB(255, 110, 84) },
	Sheriffs = { icon = "rbxassetid://71979648450119", color = Color3.fromRGB(77, 176, 255) },
}
local INK_CREAM, GOLD = Color3.fromRGB(255, 244, 216), Color3.fromRGB(255, 201, 60)

-- The kill sound: two real recordings (Pro Sound Effects). A quick "da" whose pitch slides down, then a "ding" that
-- slides up as it rings. at = when it starts, speed = pitch from and to over `bend` seconds, then hold and fade.
local TANK, ANVIL = "rbxassetid://9119915230", "rbxassetid://9113133643" -- a bullet on a metal tank, an anvil
local KILL_SOUND = {
	{ id = TANK, volume = 0.15, at = 0, speed = { 1.5, 0.85 }, bend = 0.1, hold = 0.08, fade = 0.04 },
	{ id = TANK, volume = 0.25, at = 0.13, speed = { 0.8, 1.15 }, bend = 0.35, hold = 0.6, fade = 0.7 },
	{ id = ANVIL, volume = 0.5, at = 0.13, speed = { 0.8, 1.15 }, bend = 0.35, hold = 0.6, fade = 0.7 },
}
local AFTER_SHOT = 0.1 -- seconds after your shot it starts, so it follows the gun instead of landing on it
local QUIET = 0.6 -- seconds gunshots are turned down for it

local KillEffectsController = {}

local gui: any, content: any, flash: ColorCorrectionEffect
local sparks: { Frame } = {}
local sounds: { Sound } = {}
local soundId = 0 -- goes up with every kill sound, and when one is cancelled
local streak = 0
local step: RBXScriptConnection?

-- The value at time t of a line through time, value pairs.
local function curve(t: number, ...: number): number
	local p = { ... }
	if t <= p[1] then return p[2] end
	for i = 3, #p, 2 do
		if t < p[i] then return p[i - 1] + (p[i + 1] - p[i - 1]) * (t - p[i - 2]) / (p[i] - p[i - 2]) end
	end
	return p[#p]
end

-- 0 to 1 with a small overshoot, for things that snap into place.
local function snap(x: number): number
	x = math.clamp(x, 0, 1) - 1
	return 1 + 2.7 * x ^ 3 + 1.7 * x ^ 2
end

local function hide()
	if step then step:Disconnect() end
	step = nil
	gui.Aim.Visible, gui.Words.Visible, gui.Reward.Visible, flash.Enabled = false, false, false, false
	gui.Glow.ImageTransparency = 1
end

local function setWords(word: string, other: any)
	content.Word.Text = word
	content.Player.Text = Participants.displayName(other)
	local team = if Round.mode() == "FreeForAll" then nil else TEAMS[Participants.team(other) or ""] -- no hat or star when outfits mean nothing
	content.Icon.Visible = team ~= nil
	if team then content.Icon.Image, content.Icon.ImageColor3 = team.icon, team.color end
	gui.Words.Visible = true
end

-- Words pop in, hold, then fade. The icon sits just left of the name, whatever its length.
local function drawWords(t: number, hold: number)
	gui.Words.GroupTransparency = if t < 0.19 then curve(t, 0.06, 1, 0.19, 0) else curve(t, hold, 0, hold + FADE, 1)
	content.UIScale.Scale = curve(t, 0.06, 1.3, 0.19, 1)
	local label = content.Player
	local half = label.TextBounds.X / math.max(label.AbsoluteSize.X, 1) * label.Size.X.Scale / 2
	content.Icon.Position = UDim2.fromScale(0.5 - half - 0.03, label.Position.Y.Scale)
end

-- Kills pay only while a round is played and once your data has loaded, the same as on the server (ProgressService).
local function pays(): boolean
	local round = ReplicatedStorage:FindFirstChild("Round")
	return round ~= nil and round:GetAttribute("State") == "Playing" and Players.LocalPlayer:GetAttribute("Level") ~= nil
end

-- Each line slams in from big, then both drift up and fade. `spot`: the crosshair, in pixels of the glow (the whole screen).
local function drawReward(t: number, spot: Vector2)
	local reward, screen = gui.Reward, gui.Glow.AbsoluteSize
	for i, line in { reward.Stars, reward.XP } do
		local u = (t - REWARD_AT - (i - 1) * REWARD_STEP) / REWARD_SLAM
		line.Visible = u > 0
		line.UIScale.Scale = curve(u, 0, 1.9, 0.6, 0.93, 1, 1)
	end
	local stars = reward.Stars -- the coin stands right after the number, whatever its length
	stars.Coin.Position = UDim2.fromScale(stars.Label.TextBounds.X / math.max(stars.Label.AbsoluteSize.X, 1) + 0.03, 0.5)
	local leaving = curve(t, REWARD_HOLD, 0, REWARD_HOLD + REWARD_FADE, 1)
	reward.GroupTransparency = leaving
	local gap, room = REWARD_GAP * screen.Y, REWARD_ROOM * reward.UIScale.Scale * screen.Y
	local x = spot.X + gap
	if x + room > screen.X then x = spot.X - gap - room end -- no room on the right: the other side of the crosshair
	reward.Position = UDim2.fromOffset(x, spot.Y - REWARD_RISE * leaving * screen.Y)
end

local function begin(length: number, draw: (number) -> ())
	local started = os.clock()
	draw(0)
	step = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t >= length then hide() else draw(t) end
	end)
end

local function makeSounds()
	for i, layer in KILL_SOUND do
		local sound = Instance.new("Sound")
		sound.Name = "Kill" .. i
		sound.SoundId = layer.id
		local room = Instance.new("ReverbSoundEffect") -- a light echo
		room.DecayTime, room.DryLevel, room.WetLevel = 0.9, 0, -14
		room.Parent = sound
		local film = Instance.new("EqualizerSoundEffect") -- the gunshots' old film sound, but lighter
		film.LowGain, film.MidGain, film.HighGain = -2, 1, -4
		film.Parent = sound
		sound.Parent = gui
		sounds[i] = sound
	end
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, sounds)
end

local function playKill()
	ShotSounds.quietMine() -- the kill sound takes over from the shot that got it
	soundId += 1
	local id = soundId
	local wait = math.max(0, AFTER_SHOT - CrosshairController.sinceShot())
	task.delay(wait, function()
		if soundId == id then QuietShots(QUIET) end
	end)
	for i, layer in KILL_SOUND do
		task.delay(wait + layer.at, function()
			if soundId ~= id then return end
			local sound = sounds[i]
			sound.Volume, sound.PlaybackSpeed = layer.volume, layer.speed[1]
			sound:Play()
			TweenService:Create(sound, TweenInfo.new(layer.bend, Enum.EasingStyle.Sine), { PlaybackSpeed = layer.speed[2] }):Play()
			TweenService:Create(sound, TweenInfo.new(layer.fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, layer.hold), { Volume = 0 }):Play()
		end)
	end
end

-- You died: the death sound takes over.
local function stopKill()
	soundId += 1
	for _, sound in sounds do
		TweenService:Create(sound, TweenInfo.new(0.1), { Volume = 0 }):Play()
	end
end

local function showKill(victim: any)
	hide()
	playKill()
	streak += 1
	local slot = (streak - 1) % FULL + 1
	local full, big = slot == FULL, slot == FULL or slot == FULL / 2
	local heat = 0.75 + 0.05 * (slot - 1) -- the light grows with the streak

	setWords(if full then "Six in a row!" elseif big then "Three in a row!" else "Eliminated", victim)
	local cylinder = content.Cylinder
	cylinder.UIStroke.Color = if full then GOLD else INK_CREAM
	for i = 1, FULL do cylinder["Chamber" .. i].Round.Visible = i <= slot end
	local newRound = cylinder["Chamber" .. slot].Round

	-- The crosshair follows the mouse in third person, so start from where it is now.
	local crosshair = gui.Parent:FindFirstChild("Crosshair")
	local root = crosshair and crosshair:FindFirstChild("Crosshair")
	-- Measured on screen, because on phones with a notch the two ScreenGuis start at different corners.
	local spot = root and root.AbsolutePosition - gui.Glow.AbsolutePosition
	gui.Aim.Position = if spot then UDim2.fromOffset(spot.X, spot.Y) else UDim2.fromScale(0.5, 0.5)
	local aim: Vector2 = spot or gui.Glow.AbsoluteSize / 2
	gui.Reward.Visible = pays()
	gui.Aim.Visible, flash.Enabled = true, true

	local body = Participants.character(victim)
	if body then
		local shine = Instance.new("Highlight")
		shine.FillColor, shine.OutlineColor = GOLD, INK_CREAM
		shine.FillTransparency = 0.25
		shine.DepthMode = Enum.HighlightDepthMode.Occluded
		shine.Adornee = body
		shine.Parent = gui
		Debris:AddItem(shine, 0.5)
	end

	local glowTime = if big then BIG_GLOW_TIME else GLOW_TIME
	local hold = if big then BIG_HOLD else HOLD
	local sparkCount = if big then BIG_SPARKS else SPARKS
	begin(math.max(hold + FADE, glowTime), function(t)
		gui.Glow.ImageTransparency = 1 - heat * curve(t, 0, 0, 0.08, 1, glowTime * 0.35, 0.75, glowTime, 0)
		local warm = curve(t, 0, 0, 0.07, heat, 0.87, 0)
		flash.Saturation, flash.Brightness = 0.3 * warm, 0.05 * warm
		flash.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 226, 170), warm)

		local hit = gui.Aim.Hit
		hit.Visible = t < 0.57
		hit.Size = UDim2.fromScale(1, 1):Lerp(UDim2.fromScale(1.6, 1.6), curve(t, 0, 1, 0.08, 0))

		local spread = curve(t, 0.03, 0, 0.12, 0.45, 0.28, 0.8, 0.62, 1)
		local size = 0.2 + spread * (if big then 1.18 else 0.76)
		gui.Aim.Ring.Size = UDim2.fromScale(size, size)
		gui.Aim.Ring.UIStroke.Transparency = spread ^ 2
		for i, spark in sparks do
			spark.Visible = i <= sparkCount and t < 0.65
			if not spark.Visible then continue end
			local angle = math.rad(i * 360 / sparkCount + i % 3 * 7)
			local distance = 0.17 + spread * ((if big then 0.43 else 0.27) + i % 3 * 0.09)
			spark.Position = UDim2.fromScale(0.5 + math.sin(angle) * distance, 0.5 - math.cos(angle) * distance)
			spark.Rotation = math.deg(angle)
			spark.Size = UDim2.fromScale(0.018, 0.11 * (1 - spread) + 0.02)
			spark.BackgroundTransparency = curve(t, 0.4, 0, 0.65, 1)
		end

		drawWords(t, hold)
		drawReward(t, aim)
		-- The round drops in, then the cylinder turns one notch; a full one spins right round.
		local drop = curve(t, 0.16, 0, 0.29, 1)
		newRound.Size = UDim2.fromScale(2.6 - 1.4 * drop, 2.6 - 1.4 * drop)
		newRound.BackgroundTransparency = 1 - drop
		local turn = if full then 1 - (1 - curve(t, 0.3, 0, 0.9, 1)) ^ 3 else snap((t - 0.3) / 0.18)
		cylinder.Rotation = -60 * (slot - 1) - (if full then 420 else 60) * turn
	end)
end

function KillEffectsController.start()
	local player = Players.LocalPlayer
	gui = player:WaitForChild("PlayerGui"):WaitForChild("KillEffects")
	content = gui:WaitForChild("Words"):WaitForChild("Content")
	for i = 1, BIG_SPARKS do
		sparks[i] = gui.Aim.Spark:Clone()
		sparks[i].Parent = gui.Aim
	end
	gui.Aim.Spark:Destroy()
	makeSounds()
	for name, text in { Stars = `+{Progress.KillStars}`, XP = `+{Progress.KillXP} XP` } do
		gui.Reward[name].Label.Text, gui.Reward[name].Shadow.Text = text, text
	end
	local rewardScale = Instance.new("UIScale")
	rewardScale.Parent = gui.Reward

	flash = Instance.new("ColorCorrectionEffect")
	flash.Name = "KillFlash"
	flash.Enabled = false
	flash.Parent = Lighting

	local wordsSize = gui.Words.Size
	local function fit()
		local scale = if gui.Glow.AbsoluteSize.Y < PHONE_HEIGHT then PHONE_SCALE else 1
		gui.Words.Size = UDim2.fromScale(wordsSize.X.Scale * scale, wordsSize.Y.Scale * scale)
		rewardScale.Scale = scale
	end
	gui.Glow:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- A new life starts an empty cylinder.
	player.CharacterAdded:Connect(function() streak = 0 end)
	Remotes.get("Eliminated").OnClientEvent:Connect(function(killer: any, victim: any)
		if killer == player and victim then -- nil when they just left
			showKill(victim)
		elseif victim == player then
			hide()
			stopKill()
			streak = 0
		end
	end)
end

return KillEffectsController
