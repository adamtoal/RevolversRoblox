--!strict
-- The loading screen (UI: adamtoal): the logo, whose cylinder loads itself while you wait, and a fun fact. Drives the
-- hand-built ReplicatedFirst.LoadingScreen; the look lives there. It never makes anyone wait: whoever shows it says when the
-- game is ready, then the cylinder fills, spins once and opens.
-- First screen: Start (next to this). In and out of a match: Client/Controllers/LoadingController.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Downloads = require(script.Parent:WaitForChild("Downloads") :: ModuleScript) :: any
local Config = require(script.Parent:WaitForChild("Config") :: ModuleScript) :: any

local LoadingScreen = {}

local BULLETS = 6
local FILLED = BULLETS * Config.BulletTime -- when the last bullet is in
local SPIN, DROP = Config.SpinHoles * Config.BulletTime, Config.DropHoles * Config.BulletTime
local LOOP = FILLED + SPIN + DROP
local LOCK = Config.LastSpin -- the rest is counted from when the game was ready
local OPEN = LOCK + Config.Hold
local DONE = OPEN + Config.OpenTime
local HOLE = 360 / BULLETS
local SPEED = HOLE / Config.BulletTime -- degrees a second while waiting

export type About = { mode: string?, name: string?, picture: string? }
type Bullet = { image: any, scale: any }
type Part = { object: any, property: string, from: number }

local gui: any, canvas: any, zoom: any, text: any, logo: any, cylinder: any, burst: any
local bullets: { Bullet } = {}
local sparks: { { image: any, reach: number, from: number } } = {}
local ticket = 0 -- of the screen that is showing, so an old one can't open a newer one
local still: { Part } = {} -- everything that only fades with the screen, and
local writing: { Part } = {} -- the text, which is gone before it opens: growing letters would be drawn anew every frame
local seen, readable = -1, -1 -- how much of those shows now
local logoPictures: { any } = {} -- the dots of what the logo is made of
local logoReady, logoWaited = false, 0
local clock = 0 -- seconds this screen has been moving
local lastTurn = 0
local fadeIn = 0
local readyAt: number? = nil
local readyTurn = 0 -- how far the cylinder had turned by then
local readyFill: { number } = {} -- and how far in each bullet was
local sounds: { [string]: { sound: Sound, clip: any, fade: Tween? } } = {}
local heard = 0 -- how many of the sounds of this round, or of the ending, have been played
local clicked = 0 -- how many of the bullets that go in at the ending have clicked
local step: RBXScriptConnection? = nil
local lastFact = 0

local function clamp(x: number): number
	return math.clamp(x, 0, 1)
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Everything under `root` that shows something.
local function parts(root: Instance, list: { Part })
	for _, object in root:GetDescendants() :: { any } do
		local properties = if object:IsA("UIStroke") then { "Transparency" }
			elseif object:IsA("ImageLabel") then { "ImageTransparency", "BackgroundTransparency" }
			elseif object:IsA("TextLabel") then { "TextTransparency" }
			elseif object:IsA("Frame") then { "BackgroundTransparency" }
			else {}
		for _, property in properties do
			if object[property] < 1 then table.insert(list, { object = object, property = property, from = object[property] }) end
		end
	end
end

local function fade(list: { Part }, show: number)
	for _, part in list do part.object[part.property] = 1 - (1 - part.from) * show end
end

-- One Sound per name, so it cuts itself off instead of piling up. SoundController puts them under the Effects volume.
local function play(name: string)
	local it = sounds[name]
	if not it.sound.IsLoaded then return end
	if it.fade then it.fade:Cancel() end
	it.sound:Stop() -- it would not start over while it is still playing
	it.sound.Volume = it.clip.Volume
	it.sound.PlaybackSpeed = it.clip.Speed * (if name == "Bullet" then 0.96 + 0.08 * math.random() else 1)
	it.sound:Play()
	it.sound.TimePosition = it.clip.From
	local fading = TweenService:Create(it.sound, TweenInfo.new(it.clip.Fade, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, it.clip.Hold), { Volume = 0 })
	it.fade = fading
	fading:Play()
end

-- Plays `names[heard + 1]` and on, up to `count`; of several at once only the last.
local function playUpTo(count: number, names: { string })
	if count > heard then play(names[count]) end
	heard = count
end

local function setUp()
	if gui then return end
	for name, clip in Config.Sounds do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Parent = "Loading" .. name, `rbxassetid://{clip.Id}`, SoundService
		sounds[name] = { sound = sound, clip = clip }
	end
	gui = ReplicatedFirst:WaitForChild("LoadingScreen")
	canvas = gui:WaitForChild("Canvas")
	zoom, text = canvas:WaitForChild("Zoom"), canvas:WaitForChild("Text")
	logo = zoom:WaitForChild("Logo")
	cylinder, burst = logo:WaitForChild("Cylinder"), logo:WaitForChild("Burst")
	for i = 1, BULLETS do
		local image = cylinder:WaitForChild("Rotor"):WaitForChild(`Bullet{i}`)
		bullets[i] = { image = image, scale = image:WaitForChild("Scale") }
	end
	for _, arm in burst:GetChildren() do
		local image = arm:FindFirstChild("Spark")
		if image then table.insert(sparks, { image = image, reach = arm:GetAttribute("Reach"), from = image.Position.Y.Scale }) end
	end
	parts(zoom, still) -- what is invisible in Studio (bullets, burst) is drawn by draw()
	parts(text, writing)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local own = {}
	for _, image in gui:GetDescendants() do
		if image:IsA("ImageLabel") and image.Image ~= "" and not table.find(own, image.Image) then table.insert(own, image.Image) end
	end
	logoPictures = LoadingScreen.keep(own)
	Downloads.whenOpen(function() LoadingScreen.keep({ zoom.Picture:GetAttribute("Saloon") }) end) -- not before the saloon itself
end

-- Has these pictures ready to show at once. Preloading alone isn't enough: a picture that isn't on screen still takes up to
-- half a second to appear, so each stays on it as a dot nobody can see.
function LoadingScreen.keep(pictures: { string }): { any }
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local dots = playerGui:FindFirstChild("LoadingPictures")
	if dots == nil then
		dots = Instance.new("ScreenGui")
		dots.Name, dots.ResetOnSpawn, dots.DisplayOrder = "LoadingPictures", false, -100
		dots.Parent = playerGui
	end
	local labels: { any } = {}
	for _, picture in pictures do
		local dot = Instance.new("ImageLabel")
		dot.Size, dot.BackgroundTransparency, dot.ImageTransparency, dot.Image = UDim2.fromOffset(2, 2), 1, 0.99, picture
		dot.Parent = dots
		table.insert(labels, dot)
	end
	task.spawn(function() ContentProvider:PreloadAsync(labels) end)
	return labels
end

-- On a first visit the logo still has to be downloaded: everything stands still until it is all there.
local function hasLogo(frame: number): boolean
	if logoReady then return true end
	logoWaited += frame
	logoReady = true
	for _, dot in logoPictures do logoReady = logoReady and dot.IsLoaded end
	logoReady = logoReady or logoWaited > Config.LogoWait
	logo.Visible = logoReady
	return logoReady
end

-- While waiting, `t` seconds in: how far it has turned, how far in each bullet is and how hard a bullet just hit.
local function waiting(t: number): (number, { number }, number)
	t %= LOOP
	local bump, fill = 0, {}
	local out = smooth(clamp((t - FILLED - SPIN) / DROP))
	for i = 1, BULLETS do
		local since = t - (i - 1) * Config.BulletTime
		fill[i] = clamp(since / Config.BulletTime * 1.6) * (1 - out)
		local hit = since - Config.BulletTime / 2
		if hit > 0 then bump += 0.05 * math.exp(-hit * 12) end
	end
	return SPEED * t + 360 * smooth(clamp((t - FILLED) / SPIN)), fill, bump
end

local WAITING_SOUNDS = { "Bullet", "Bullet", "Bullet", "Bullet", "Bullet", "Bullet", "Spin" }
local ENDING_SOUNDS = { "Spin", "Lock", "Open" }

local function draw(frame: number)
	local moved = if hasLogo(frame) then math.min(frame, Config.LongestStep) else 0
	clock += moved
	local turn, fill, bump = waiting(clock)
	local glow, burstAt, opening = bump * 3, 0, 0
	if not (readyAt and clock > readyAt) then
		local t = clock % LOOP
		playUpTo(if t >= FILLED then BULLETS + 1 else math.clamp(math.floor(t / Config.BulletTime + 0.5), 0, BULLETS), WAITING_SOUNDS)
	else
		local since = clock - readyAt
		playUpTo(if since >= OPEN then 3 elseif since >= LOCK then 2 else 1, ENDING_SOUNDS)
		local spin = clamp(since / LOCK)
		-- From the speed it had to a standstill with a hole on top, one turn further.
		local rest = (math.ceil(readyTurn / HOLE) * HOLE + 360) - readyTurn
		turn = readyTurn + (spin ^ 3 - 2 * spin ^ 2 + spin) * SPEED * LOCK + smooth(spin) * rest
		local missing, landed = 0, 0
		for i = 1, BULLETS do
			local had = readyFill[i]
			fill[i] = math.max(had, clamp((since - missing * Config.FillStep) / Config.FillTime))
			if had < 1 then
				missing += 1
				if fill[i] >= 1 then landed += 1 end
			end
		end
		if landed > clicked then play("Bullet") end
		clicked = landed
		glow, burstAt, opening = spin, clamp((since - LOCK) / Config.BurstTime), clamp((since - OPEN) / Config.OpenTime)
		bump = if since > LOCK then 0.26 * math.exp(-(since - LOCK) * 9) else -0.08 * smooth(spin)
		canvas.Flash.BackgroundTransparency = if since > LOCK then 0.65 + 0.35 * clamp((since - LOCK) / 0.16) else 1
		if since >= DONE then
			if step then step:Disconnect() end
			step = nil
			gui.Enabled = false
			return
		end
	end

	local show = math.min(if fadeIn > 0 then clamp(clock / fadeIn) else 1, 1 - smooth(clamp(opening * 1.5 - 0.2)))
	local read = show * (1 - clamp(opening * 4))
	if show ~= seen then fade(still, show) end
	if read ~= readable then fade(writing, read) end
	seen, readable = show, read

	-- Fast, the bullets smear out along their circle.
	local speed = if moved > 0 then math.abs(turn - lastTurn) / moved else 0
	lastTurn = turn
	local blur = if speed > 2000 then 0 else smooth(clamp((speed - Config.BlurFrom) / (Config.BlurFull - Config.BlurFrom))) -- a new round starts at 0 again
	local full = 0
	for i, bullet in bullets do
		full += fill[i] / BULLETS
		bullet.image.ImageTransparency = 1 - fill[i] * (1 - 0.8 * blur) * show
		bullet.scale.Scale = 1.7 - 0.7 * smooth(fill[i])
	end
	cylinder.Rotor.Rotation = turn % 360
	cylinder.Rotor.Smear.ImageTransparency = 1 - blur * full * show
	cylinder.Rotor.Streak.ImageTransparency = 1 - blur * 0.8 * show
	cylinder.Scale.Scale = 1 + bump
	burst.Glow.ImageTransparency = 1 - math.min(math.max(glow, blur * 0.5), 1) * 0.9 * show
	local out, bursting = 1 - (1 - burstAt) ^ 3, burstAt > 0 and burstAt < 1
	burst.Ring.Size = UDim2.fromScale(0.9 + 4.3 * out, 0.9 + 4.3 * out)
	burst.Ring.Line.Thickness = 0.16 * (1 - burstAt) / (0.9 + 4.3 * out)
	burst.Ring.Line.Transparency = if bursting then burstAt else 1
	for _, spark in sparks do
		spark.image.Position = UDim2.fromScale(0.5, spark.from - spark.reach * out)
		spark.image.ImageTransparency = if bursting then smooth(burstAt) else 1
	end
	zoom.Scale.Scale = 1 + (Config.OpenZoom - 1) * opening * opening
end

local function fact(): string
	local index = Random.new():NextInteger(1, #Config.Facts - (if lastFact > 0 then 1 else 0))
	if lastFact > 0 and index >= lastFact then index += 1 end
	lastFact = index
	return (string.gsub(Config.Facts[index], "%*(.-)%*", `<font color="#{Config.FactColor}">%1</font>`))
end

-- Covers the game. "Join" is the orange one, "Match" the map in `about`, "Lobby" the saloon. Returns what finish() needs.
function LoadingScreen.show(kind: "Join" | "Match" | "Lobby", about: About?): number
	setUp()
	ticket += 1
	readyAt = nil
	fadeIn = if kind == "Join" or gui.Enabled then 0 else Config.FadeIn
	clock, lastTurn, heard = 0, 0, 0
	local picture, match = zoom.Picture, kind == "Match"
	zoom.Join.Visible, picture.Visible, text.Map.Visible = kind == "Join", kind ~= "Join", match
	picture.Image = if match then about and about.picture or "" else picture:GetAttribute("Saloon")
	if match and about then
		text.Map.Label.Text = about.name or ""
		for _, tag in text.Map:GetChildren() do
			if tag:IsA("Frame") then tag.Visible = tag.Name == about.mode end
		end
	end
	local place = logo:GetAttribute(if match then "MatchPlace" else "Place") :: Vector2
	logo.Position = UDim2.fromScale(0.5, place.X)
	local size = logo:GetAttribute("FullSize") or logo.Size
	logo:SetAttribute("FullSize", size)
	logo.Size = UDim2.fromScale(size.X.Scale * place.Y, size.Y.Scale * place.Y)
	text.Fact.Text = fact()

	-- It opens through the cylinder: grow round that, without moving anything now.
	zoom.AnchorPoint, zoom.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	zoom.Scale.Scale, canvas.Flash.BackgroundTransparency = 1, 1
	draw(0)
	gui.Enabled = true
	if step == nil then step = RunService.RenderStepped:Connect(draw) end
	return ticket
end

-- The game is ready: fill up, burst and open. Does nothing if another screen has been shown since.
function LoadingScreen.finish(shown: number)
	if shown ~= ticket or readyAt then return end
	-- Never before the game is covered: what it hides happens now.
	readyAt = math.max(clock, fadeIn)
	readyTurn, readyFill = waiting(readyAt :: number)
	heard, clicked = 0, 0
	local center = (cylinder.AbsolutePosition + cylinder.AbsoluteSize / 2 - canvas.AbsolutePosition) / canvas.AbsoluteSize
	zoom.AnchorPoint, zoom.Position = center, UDim2.fromScale(center.X, center.Y)
end

-- Shows a screen until ready() says so, or it has been too long. Doesn't yield.
function LoadingScreen.cover(kind: "Join" | "Match" | "Lobby", about: About?, ready: () -> boolean)
	local shown = LoadingScreen.show(kind, about)
	local giveUp = os.clock() + (if kind == "Join" then Config.GiveUpJoining else Config.GiveUp)
	task.spawn(function()
		while shown == ticket and not ready() and os.clock() < giveUp do
			RunService.Heartbeat:Wait()
		end
		-- Putting you there freezes the game for a moment: let that pass first, so the best part is smooth.
		local settled, calm = os.clock() + Config.Settle, 0
		while calm < 3 and os.clock() < settled do
			calm = if RunService.RenderStepped:Wait() < Config.SmoothFrame then calm + 1 else 0
		end
		LoadingScreen.finish(shown)
	end)
end

return LoadingScreen
