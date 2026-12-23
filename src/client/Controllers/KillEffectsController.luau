--!strict
-- What a player sees and hears when they eliminate someone (UI: adamtoal): a hitmarker with a ring, gold light at
-- the screen edges, warmer colours, and the victim's name over a tiny cylinder that gains a round for every kill in a row.
-- Also shows who eliminated them. Drives the hand-built StarterGui.KillEffects; the look lives there.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript) :: any

local PHONE_HEIGHT, PHONE_SCALE = 560, 1.3
local FULL = 6 -- rounds in the cylinder
local NOTES = { 0, 2, 4, 7, 9, 12 } -- semitones the ting rises, per kill in a row
local CHIME = { 0, 4, 7, 12 }
local HOLD, BIG_HOLD, DEATH_HOLD, FADE = 0.7, 0.95, 1.6, 0.45 -- seconds the words stay, and take to fade
local GLOW_TIME, BIG_GLOW_TIME = 0.8, 1.15
local SPARKS, BIG_SPARKS = 10, 18
local TEAMS: { [string]: any } = {
	Cowboys = { icon = "rbxassetid://96199143207068", color = Color3.fromRGB(255, 110, 84) },
	Sheriffs = { icon = "rbxassetid://71979648450119", color = Color3.fromRGB(77, 176, 255) },
}
local INK_CREAM, GOLD = Color3.fromRGB(255, 244, 216), Color3.fromRGB(255, 201, 60)

local KillEffectsController = {}

local gui: any, content: any, flash: ColorCorrectionEffect
local sparks: { Frame } = {}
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

local function sound(name: string, semitones: number, delay: number?)
	local source = gui[name] :: Sound
	if source.SoundId == "" then return end
	task.delay(delay or 0, function()
		local copy = source:Clone()
		copy.PlaybackSpeed = 2 ^ (semitones / 12)
		copy.Parent = gui
		copy:Play()
		Debris:AddItem(copy, 2)
	end)
end

local function hide()
	if step then step:Disconnect() end
	step = nil
	gui.Aim.Visible, gui.Words.Visible, flash.Enabled = false, false, false
	gui.Glow.ImageTransparency = 1
end

local function setWords(word: string, other: any)
	content.Word.Text = word
	content.Player.Text = other.DisplayName
	local team = other.Team and TEAMS[other.Team.Name]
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

local function begin(length: number, draw: (number) -> ())
	local started = os.clock()
	draw(0)
	step = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t >= length then hide() else draw(t) end
	end)
end

local function showKill(victim: any)
	hide()
	streak += 1
	local slot = (streak - 1) % FULL + 1
	local full, big = slot == FULL, slot == FULL or slot == FULL / 2
	local heat = 0.75 + 0.05 * (slot - 1) -- the light grows with the streak

	setWords(if full then "Six in a row!" elseif big then "Three in a row!" else "Eliminated", victim)
	local cylinder = content.Cylinder
	cylinder.Visible = true
	cylinder.UIStroke.Color = if full then GOLD else INK_CREAM
	for i = 1, FULL do cylinder["Chamber" .. i].Round.Visible = i <= slot end
	local newRound = cylinder["Chamber" .. slot].Round

	-- The crosshair follows the mouse in third person, so start from where it is now.
	local crosshair = gui.Parent:FindFirstChild("Crosshair")
	local root = crosshair and crosshair:FindFirstChild("Crosshair")
	-- Measured on screen, because on phones with a notch the two ScreenGuis start at different corners.
	local spot = root and root.AbsolutePosition - gui.Glow.AbsolutePosition
	gui.Aim.Position = if spot then UDim2.fromOffset(spot.X, spot.Y) else UDim2.fromScale(0.5, 0.5)
	gui.Aim.Visible, flash.Enabled = true, true

	if typeof(victim.Character) == "Instance" then
		local shine = Instance.new("Highlight")
		shine.FillColor, shine.OutlineColor = GOLD, INK_CREAM
		shine.FillTransparency = 0.25
		shine.DepthMode = Enum.HighlightDepthMode.Occluded
		shine.Adornee = victim.Character
		shine.Parent = gui
		Debris:AddItem(shine, 0.25)
	end

	sound("Thump", 0)
	sound("Ting", NOTES[slot])
	if big then
		for i = 1, if full then 4 else 3 do sound("Ting", CHIME[i], 0.14 + 0.075 * (i - 1)) end
	end

	local glowTime = if big then BIG_GLOW_TIME else GLOW_TIME
	local hold = if big then BIG_HOLD else HOLD
	local sparkCount = if big then BIG_SPARKS else SPARKS
	begin(math.max(hold + FADE, glowTime), function(t)
		gui.Glow.ImageTransparency = 1 - heat * curve(t, 0, 0, 0.08, 1, glowTime * 0.35, 0.75, glowTime, 0)
		local warm = curve(t, 0, 0, 0.07, heat, 0.62, 0)
		flash.Saturation, flash.Brightness = 0.3 * warm, 0.05 * warm
		flash.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 226, 170), warm)

		local hit = gui.Aim.Hit
		hit.Visible = t < 0.32
		hit.Size = UDim2.fromScale(1, 1):Lerp(UDim2.fromScale(1.6, 1.6), curve(t, 0, 1, 0.08, 0))

		local spread = curve(t, 0.03, 0, 0.12, 0.45, 0.22, 0.8, 0.37, 1)
		local size = 0.2 + spread * (if big then 1.18 else 0.76)
		gui.Aim.Ring.Size = UDim2.fromScale(size, size)
		gui.Aim.Ring.UIStroke.Transparency = spread ^ 2
		for i, spark in sparks do
			spark.Visible = i <= sparkCount and t < 0.4
			if not spark.Visible then continue end
			local angle = math.rad(i * 360 / sparkCount + i % 3 * 7)
			local distance = 0.17 + spread * ((if big then 0.43 else 0.27) + i % 3 * 0.09)
			spark.Position = UDim2.fromScale(0.5 + math.sin(angle) * distance, 0.5 - math.cos(angle) * distance)
			spark.Rotation = math.deg(angle)
			spark.Size = UDim2.fromScale(0.018, 0.11 * (1 - spread) + 0.02)
			spark.BackgroundTransparency = curve(t, 0.2, 0, 0.4, 1)
		end

		drawWords(t, hold)
		-- The round drops in, then the cylinder turns one notch; a full one spins right round.
		local drop = curve(t, 0.16, 0, 0.29, 1)
		newRound.Size = UDim2.fromScale(2.6 - 1.4 * drop, 2.6 - 1.4 * drop)
		newRound.BackgroundTransparency = 1 - drop
		local turn = if full then 1 - (1 - curve(t, 0.3, 0, 0.9, 1)) ^ 3 else snap((t - 0.3) / 0.18)
		cylinder.Rotation = -60 * (slot - 1) - (if full then 420 else 60) * turn
	end)
end

local function showDeath(killer: any)
	hide()
	streak = 0
	setWords("Eliminated by", killer)
	content.Cylinder.Visible = false
	begin(DEATH_HOLD + FADE, function(t) drawWords(t, DEATH_HOLD) end)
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

	flash = Instance.new("ColorCorrectionEffect")
	flash.Name = "KillFlash"
	flash.Enabled = false
	flash.Parent = Lighting

	local wordsSize = gui.Words.Size
	local function fit()
		local scale = if gui.Glow.AbsoluteSize.Y < PHONE_HEIGHT then PHONE_SCALE else 1
		gui.Words.Size = UDim2.fromScale(wordsSize.X.Scale * scale, wordsSize.Y.Scale * scale)
	end
	gui.Glow:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- A new life starts an empty cylinder.
	player.CharacterAdded:Connect(function() streak = 0 end)
	Remotes.get("Eliminated").OnClientEvent:Connect(function(killer: any, victim: any)
		if killer == player then
			showKill(victim)
		elseif victim == player then
			showDeath(killer)
		end
	end)
end

return KillEffectsController
