--!strict
-- A match is about to start and you are in a menu: a fuse burns down along the bottom edge of the screen (hand-built
-- StarterGui.MatchFuse, numbers in Config/UiMotion.Fuse). It covers nothing of the menu and takes no clicks.
-- Its sound is also that of the dynamite in the saloon (MatchDynamiteController).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Fuse = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any).Fuse
local Sizzle = (require(ReplicatedStorage.Shared.Config:WaitForChild("UiSounds") :: ModuleScript) :: any).Fuse
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Juice = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Juice") :: ModuleScript) :: any
local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript)
local SoundController = require(script.Parent:WaitForChild("SoundController") :: ModuleScript)

local TWIST = Vector2.new(0.36, 0.6) -- one twist of the rope, of the strip's height; they lean and overlap a little
local STEP = 0.36

local MatchFuseController = {}

-- Returns what has to run every frame. lit: the fuse is burning. t: for how long. Someone who comes in late hears it from there
-- on; the fizz at the end rings out after the match has started.
local function sizzle(): (dt: number, lit: boolean, t: number) -> ()
	local clips, ends = {}, 0
	for i, part in Sizzle.Parts do
		local clip, low = Instance.new("Sound"), Instance.new("EqualizerSoundEffect")
		clip.Name, clip.SoundId, clip.Volume = "Fuse" .. i, `rbxassetid://{part.Id}`, 0
		low.LowGain, low.MidGain, low.HighGain, low.Parent = Sizzle.Low, Sizzle.Mid, 0, clip
		clip.Parent = SoundService
		clips[i], ends = clip, math.max(ends, part.At + part.Long)
	end
	ends = math.max(ends, Fuse.From + Sizzle.MusicStay)
	Downloads.later(Downloads.MATCH, clips)

	local at, loud, music = math.huge, 0, 1 -- at: where in the sizzle we are; past its end = silent
	return function(dt: number, lit: boolean, t: number)
		music = math.clamp(music + (if lit or at < ends then -dt / Sizzle.MusicDown else dt / Sizzle.MusicUp) * (1 - Sizzle.Music), Sizzle.Music, 1)
		SoundController.soften(music)
		if lit then at, loud = t, 1 elseif at < ends then
			at += dt
			if at < Fuse.From then loud = math.max(loud - dt / Sizzle.FadeOut, 0) end
			if loud == 0 then at = math.huge end
		end
		for i, part in Sizzle.Parts do
			local clip, now = clips[i], at - part.At
			if now < 0 or now >= part.Long then
				if clip.Playing then clip:Stop() end
				continue
			end
			if not clip.Playing then
				clip:Play()
				clip.TimePosition = part.From + now
			end
			local fade = math.min(1, now / part.In, (part.Long - now) / part.Out)
			clip.Volume = loud * fade * (part.Loud + (part.LoudEnd - part.Loud) * now / part.Long) / part.Peak
		end
	end
end

function MatchFuseController.start()
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("MatchFuse") :: any
	local round = ReplicatedStorage:WaitForChild("Round")
	local strip, rope, spark = gui.Strip, gui.Strip.Rope, gui.Strip.Spark
	local hear = sizzle()
	local up, ropeFor, sparkAt = 0, Vector2.zero, 0 -- up: 0 = below the screen, 1 = there

	local function layRope(size: Vector2)
		ropeFor = size
		rope:ClearAllChildren()
		for i = 0, math.ceil(size.X / (size.Y * STEP)) do
			local twist = gui.Templates.Twist:Clone()
			twist.Size = UDim2.fromOffset(size.Y * TWIST.X, size.Y * TWIST.Y)
			twist.Position = UDim2.new(0, i * size.Y * STEP, 0.56, 0)
			twist.Parent = rope
		end
	end

	RunService.PreRender:Connect(function(dt: number)
		local left = ((round:GetAttribute("EndsAt") or 0) :: number) - Workspace:GetServerTimeNow()
		local due = left > 0 and left <= Fuse.From and round:GetAttribute("State") == "Countdown" and player.Team ~= nil
		local show = due and MenuController.isOpen()
		hear(dt, show or due and not player:GetAttribute("SittingOut"), Fuse.From - left)
		if not show and up == 0 then return end
		up = if GuiService.ReducedMotionEnabled then (if show then 1 else 0) else math.clamp(up + (if show then dt else -dt) / Fuse.SlideTime, 0, 1)
		gui.Enabled = up > 0
		strip.AnchorPoint = Vector2.new(0, 1 - (1 - up) ^ 3)
		if strip.AbsoluteSize ~= ropeFor then layRope(strip.AbsoluteSize) end

		local burning = math.clamp(left / Fuse.From, 0, 1)
		rope.Size, gui.Strip.Burnt.Size = UDim2.fromScale(burning, 1), UDim2.fromScale(1 - burning, gui.Strip.Burnt.Size.Y.Scale)
		spark.Position = UDim2.fromScale(burning, spark.Position.Y.Scale)
		local now = os.clock()
		spark.Star.Rotation = now * 140 % 360
		spark.Glow.ImageTransparency = 0.25 + 0.12 * math.sin(now * 17) + 0.08 * math.sin(now * 29) -- flickers
		if show and now >= sparkAt then
			sparkAt = now + Fuse.SparkEvery
			Juice.fuseAt(spark)
		end
		local seconds = math.ceil(math.max(left, 0))
		gui.Strip.Label.Text = `Match starts in <font color="{if seconds <= Fuse.Hurry then "#ff7a4d" else "#ffcf55"}">{seconds}</font>`
	end)
end

return MatchFuseController
