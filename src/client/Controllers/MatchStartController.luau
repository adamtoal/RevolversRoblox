--!strict
-- How a match begins (UI: adamtoal): the camera flies over the map and down to you, then 3, 2, 1, Draw!
-- RoundService holds everyone still meanwhile (Round.waiting) and says when it ends: StartsAt on ReplicatedStorage.Round.
-- In Bounty a sign with the rules hangs over it until the 3. Drives the hand-built StarterGui.MatchStart; the look lives there. The flight goes between the CFrame attributes FlyFrom
-- and FlyTo on the map (docs/ASSETS.md); without them only the countdown shows. CameraController draws what `film` returns.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Match = require(Shared:WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local Start = require(Shared:WaitForChild("Config"):WaitForChild("MatchStart") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Standings = require(Shared:WaitForChild("Standings") :: ModuleScript)
local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript) :: any

local MatchStartController = {}

type Part = { object: any, property: string, from: number }

local me = Players.LocalPlayer
local round: Instance
local gui: any
local counts: { any } = {}
local faded: { [any]: { Part } } = {}
local running = false
local sounds: { [string]: Sound } = {}
local fades: { [string]: Tween } = {}
local whooshes: { Sound } = {}
local tunes: { Sound } = {}
local queue: { number } = {} -- the tunes still to come, shuffled
local lastTune = 0
local heard = 0 -- how many of 3, 2, 1, Draw! have sounded

local function clamp(x: number): number
	return math.clamp(x, 0, 1)
end

local function smooth(x: number): number
	x = clamp(x)
	return x * x * (3 - 2 * x)
end

local function easeOut(x: number): number
	return 1 - (1 - clamp(x)) ^ 3
end

-- Fades everything under `root`: one by one, because a CanvasGroup would make it blurry.
local function show(root: any, amount: number)
	root.Visible = amount > 0
	if not root.Visible then return end
	if faded[root] == nil then
		local parts: { Part } = {}
		local all = root:GetDescendants()
		table.insert(all, root)
		for _, object in all :: { any } do
			local property = if object:IsA("UIStroke") then "Transparency" elseif object:IsA("TextLabel") then "TextTransparency" elseif object:IsA("ImageLabel") then "ImageTransparency" elseif object:IsA("Frame") then "BackgroundTransparency" else nil
			if property and object[property] < 1 then table.insert(parts, { object = object, property = property, from = object[property] }) end
		end
		faded[root] = parts
	end
	for _, part in faded[root] do part.object[part.property] = 1 - (1 - part.from) * amount end
end

-- A point on the way down: from the end of the glide, in over `above`, to `to`.
local function along(from: Vector3, onward: Vector3, above: Vector3, to: Vector3, x: number): Vector3
	local y = 1 - x
	return from * y ^ 3 + (from + onward) * 3 * x * y * y + above * 3 * x * x * y + to * x ^ 3
end

-- The way down that goes through the fewest things.
local function pickAbove(from: Vector3, onward: Vector3, to: CFrame): Vector3
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { me.Character :: Instance }
	local best, fewest = Vector3.zero, math.huge
	for _, offset in Start.Above do
		local above = to.Position + to:VectorToWorldSpace(offset)
		local hits, last = 0, from
		for i = 1, Start.Checks do
			local point = along(from, onward, above, to.Position, i / Start.Checks)
			if Workspace:Raycast(last, point - last, params) then hits += 1 end
			last = point
		end
		if hits < fewest then best, fewest = above, hits end
		if hits == 0 then break end
	end
	return best
end

-- What CameraController shows instead of the normal view, `clock()` seconds into the start, and how many degrees
-- wider than normal; nil once it has landed.
local function newFilm(from: CFrame, to: CFrame, clock: () -> number): (CFrame) -> (CFrame?, number?)
	local onward = (to.Position - from.Position) / Start.Glide * Start.Dive / 3 -- keeps its speed into the dive
	local above: Vector3? = nil
	return function(normal: CFrame): (CFrame?, number?)
		local t = clock()
		if t >= Start.Glide + Start.Dive then return nil, nil end
		if t < Start.Glide then return from:Lerp(to, clamp(t / Start.Glide)), 0 end
		local x = (t - Start.Glide) / Start.Dive
		above = above or pickAbove(to.Position, onward, normal)
		local eased = x + (smooth(x) - x) * x
		return CFrame.new(along(to.Position, onward, above :: Vector3, normal.Position, eased)) * to.Rotation:Lerp(normal.Rotation, smooth(x)), Start.Rush * math.sin(math.pi * x) ^ 2
	end
end

local function writeTitle()
	local mode = Round.mode()
	local cards = ReplicatedStorage.Assets:FindFirstChild("MapCards")
	local card = cards and cards:FindFirstChild(round:GetAttribute("Map") or "")
	local name = card and card:GetAttribute("DisplayName") or round:GetAttribute("Map") or ""
	gui.Title.Map.Label.Text, gui.Title.Map.Shade.Text = name, name
	local tags = gui.Title.Tags
	for _, name in Match.Modes do tags[name].Visible = name == mode end
	tags.Goal.Label.Text = Standings.goal()
	for _, team in { "Cowboys", "Sheriffs" } do
		tags[team].Visible = mode == "TeamDeathmatch" and me.Team ~= nil and me.Team.Name == team
	end
end

-- One of the numbers or the word, `t` seconds after it came: it slams in, then goes.
local function drawBig(item: any, t: number, length: number)
	local on = t >= 0 and t < length
	show(item, if on then clamp(t / 0.07) * (1 - smooth((t - length + Start.Out) / Start.Out)) else 0)
	if on then item.Scale.Scale = 1 + Start.Slam * (1 - easeOut(t / Start.SlamTime)) end
end

local function drawRing(t: number)
	local x = t / Start.RingTime
	gui.Ring.Visible = x > 0 and x < 1
	if not gui.Ring.Visible then return end
	local size = Start.RingFrom + (Start.RingTo - Start.RingFrom) * easeOut(x)
	gui.Ring.Size = UDim2.fromScale(size, size)
	gui.Ring.Line.Transparency = x
end

-- `due`: how many of 3, 2, 1, Draw! have come.
local function playUpTo(due: number)
	if due > heard then
		local name = if due > #counts then "Draw" else "Count"
		local sound, clip = sounds[name], Start.Sounds[name]
		if fades[name] then fades[name]:Cancel() end
		sound:Stop() -- it would not start over while it is still playing
		sound.Volume = clip.Volume
		sound:Play()
		sound.TimePosition = clip.From
		fades[name] = TweenService:Create(sound, TweenInfo.new(clip.Fade, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, clip.Hold), { Volume = 0 })
		fades[name]:Play()
	end
	heard = due
end

local function draw(t: number)
	local seen = clamp(t / Start.TitleIn) * (1 - smooth((t - Start.Glide + Start.TitleOut) / Start.TitleOut))
	show(gui.Title, seen)
	local place = gui.Title:GetAttribute("Place") :: UDim2
	gui.Title.Position = place - UDim2.fromScale(Start.TitleSlide * (1 - easeOut(t / Start.TitleIn)), 0)
	local since = t - (Match.IntroTime - #counts)
	show(gui.Rules, if Round.mode() == "Bounty" then clamp((t - Start.RulesAt) / Start.TitleIn) * (1 - smooth((since + Start.RulesOut) / Start.RulesOut)) else 0) -- gone when the 3 comes
	gui.Rules.Scale.Scale = 1 - Start.RulesPop * (1 - easeOut((t - Start.RulesAt) / Start.TitleIn))
	for i, item in counts do drawBig(item, since - (i - 1), 1) end
	drawBig(gui.Draw, since - #counts, Start.WordTime)
	playUpTo(math.clamp(math.floor(since) + 1, 0, #counts + 1))
	drawRing(if since < 0 then -1 elseif since < #counts then since % 1 else since - #counts)
end

local function playTune(left: number)
	if #queue == 0 then
		for i in tunes do queue[i] = i end
		Random.new():Shuffle(queue)
		if queue[#queue] == lastTune then queue[1], queue[#queue] = queue[#queue], queue[1] end
	end
	local pick = table.remove(queue) :: number
	lastTune = pick
	local tune, clip = tunes[pick], Start.Tunes[pick]
	tune.Volume = clip.Volume
	tune:Play()
	tune.TimePosition = clip.From
	local fade = TweenService:Create(tune, TweenInfo.new(Start.TuneFade, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, left), { Volume = 0 })
	fade.Completed:Once(function() tune:Stop() end)
	fade:Play()
end

local function armed(): BasePart?
	local character = me.Character
	return if character and character:GetAttribute("Armed") == true then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- From being put on the map (under the loading screen) until Draw! has faded.
local function run()
	if running then return end
	running = true
	while Round.waiting() and (armed() == nil or Round.loading()) do RunService.Heartbeat:Wait() end
	local startsAt = round:GetAttribute("StartsAt") :: number
	local function clock(): number
		return Workspace:GetServerTimeNow() - startsAt + Match.IntroTime
	end
	local root = armed()
	if root and Round.waiting() then
		CameraController.face(root.CFrame.LookVector)
		writeTitle()
		local map = Workspace:FindFirstChild("Map")
		local from, to = map and map:GetAttribute("FlyFrom"), map and map:GetAttribute("FlyTo")
		if typeof(from) == "CFrame" and typeof(to) == "CFrame" then
			CameraController.film = newFilm(from, to, clock)
			if clock() < 1 then -- else loading took so long that only a scrap of it would play
				task.delay(math.max(-clock(), 0), function()
					if CameraController.film then playTune(Start.Glide - math.max(clock(), 0)) end
				end)
			end
			local pick = math.random(#whooshes)
			local wait = Start.Glide + Start.RushPeak - Start.Whooshes[pick].Peak - clock()
			if wait > 0 then -- else loading took longer than the glide
				task.delay(wait, function()
					if CameraController.film then whooshes[pick]:Play() end
				end)
			end
		end
		gui.Enabled, heard = true, 0
		while armed() and Round.state() == "Playing" and clock() < Match.IntroTime + Start.WordTime do
			draw(clock())
			RunService.RenderStepped:Wait()
		end
		gui.Enabled = false
		CameraController.film = nil
	end
	running = false
end

function MatchStartController.start()
	round = ReplicatedStorage:WaitForChild("Round")
	gui = me:WaitForChild("PlayerGui"):WaitForChild("MatchStart")
	gui.Enabled = false
	for i = 3, 1, -1 do table.insert(counts, gui:WaitForChild(`Count{i}`)) end
	for name, clip in Start.Sounds do
		local sound = Instance.new("Sound") -- SoundController puts it under the Effects volume
		sound.Name, sound.SoundId, sound.Volume, sound.PlaybackSpeed = "MatchStart" .. name, `rbxassetid://{clip.Id}`, clip.Volume, clip.Speed
		sound.Parent = SoundService
		sounds[name] = sound
	end
	for i, clip in Start.Whooshes do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Volume = `MatchStartWhoosh{i}`, `rbxassetid://{clip.Id}`, clip.Volume
		sound.Parent = SoundService
		whooshes[i] = sound
	end
	for i, clip in Start.Tunes do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId = `MatchStartTune{i}`, `rbxassetid://{clip.Id}`
		sound.Parent = SoundService
		tunes[i] = sound
	end
	local function changed()
		if Round.waiting() and me.Team then run() end
	end
	round:GetAttributeChangedSignal("Waiting"):Connect(changed)
	round:GetAttributeChangedSignal("State"):Connect(changed)
	me:GetPropertyChangedSignal("Team"):Connect(changed)
	changed()
end

return MatchStartController
