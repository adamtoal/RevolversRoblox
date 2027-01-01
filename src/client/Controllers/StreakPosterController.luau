--!strict
-- "Player - 10 Killstreak!" on a wanted poster at the left, for everyone in the match, bots' streaks too.
-- One at a time; the next waits its turn. The server counts: attribute Streak on each participant (RoundService).
-- Drives the hand-built StarterGui.StreakPoster. Numbers and colours: Config/StreakPoster.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Auras = require(Shared:WaitForChild("Config"):WaitForChild("Auras") :: ModuleScript)
local Config = require(Shared:WaitForChild("Config"):WaitForChild("StreakPoster") :: ModuleScript) :: any
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Medals = require(Shared:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local AuraController = require(script.Parent:WaitForChild("AuraController") :: ModuleScript) :: any
local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any
local Portrait = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Portrait") :: ModuleScript) :: any
local UiSounds = require((script.Parent :: any).Parent.Ui:WaitForChild("UiSounds") :: ModuleScript) :: any

local SLIDE_IN = TweenInfo.new(Config.SlideIn, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE_OUT = TweenInfo.new(Config.SlideOut, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local STAMP = TweenInfo.new(Config.StampTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local BIG = 2.2 -- the medal's size when it comes down

type News = { who: any, level: number }

local StreakPosterController = {}

local poster: any
local home: UDim2
local away: UDim2
local waiting: { News } = {}
local running: thread?

local function medalImage(level: number): string
	for _, medal in Medals.List do
		if medal.Id == Config.Levels[level].Medal then return medal.Image end
	end
	return ""
end

local function show(news: News)
	local who, look = news.who, Config.Levels[news.level]
	local kills = Auras.Levels[news.level].Kills
	local team = if Round.alone() then nil else Participants.team(who)
	poster.PlayerName.Text = Participants.displayName(who)
	poster.PlayerName.UIGradient.Color = Config.Teams[team or ""] or Config.NoTeam
	poster.Number.Text = tostring(kills)
	poster.Number.UIGradient.Color, poster.Word.UIGradient.Color = look.Colors, look.Colors
	poster.Word.Position = UDim2.fromScale(poster.Word:GetAttribute(if kills < 10 then "AfterOneDigit" else "AfterTwoDigits"), poster.Word.Position.Y.Scale)
	poster.Medal.Image = medalImage(news.level)
	poster.Medal.UIScale.Scale, poster.Medal.ImageTransparency = BIG, 1

	poster.Position, poster.Rotation = away, Config.Tilt
	poster.Visible = true
	Portrait(poster.Photo, who, true)
	UiSounds.play("Streak")
	TweenService:Create(poster, SLIDE_IN, { Position = home, Rotation = 0 }):Play()
	task.wait(Config.Stamp)
	TweenService:Create(poster.Medal.UIScale, STAMP, { Scale = 1 }):Play()
	TweenService:Create(poster.Medal, TweenInfo.new(Config.StampTime / 3), { ImageTransparency = 0 }):Play()
	task.wait(Config.Hold - Config.Stamp)
	TweenService:Create(poster, SLIDE_OUT, { Position = away }):Play()
	task.wait(Config.SlideOut)
	poster.Visible = false
	task.wait(Config.Gap)
end

local function run()
	while #waiting > 0 do
		local news = table.remove(waiting, 1) :: News
		if news.who.Parent and Participants.team(news.who) then show(news) end -- still in the match
	end
	running = nil
end

local function clear()
	if running then task.cancel(running) end
	running = nil
	table.clear(waiting)
	poster.Visible = false
end

local function watch(who: any)
	local function level(): number return AuraController.level(who:GetAttribute("Streak") or 0) end
	local last = level()
	who:GetAttributeChangedSignal("Streak"):Connect(function()
		local now = level()
		local up = now > last
		last = now
		if not up or Round.state() ~= "Playing" or Players.LocalPlayer.Team == nil or #waiting >= Config.MostWaiting or not PlayerSettings.get("StreakPosters") then return end
		table.insert(waiting, { who = who, level = now })
		if running == nil then running = task.spawn(run) end
	end)
end

function StreakPosterController.start()
	poster = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("StreakPoster"):WaitForChild("Poster")
	home = poster.Position
	away = home - UDim2.fromScale(0.3, 0)
	local size = poster.Size
	PlayerSettings.follow("HudSize", function(scale: number) poster.Size = UDim2.fromScale(size.X.Scale, size.Y.Scale * scale) end)
	Participants.onAdded(watch)
	ReplicatedStorage:WaitForChild(Round.FOLDER_NAME):GetAttributeChangedSignal("State"):Connect(clear) -- not over the winner screen
	Players.LocalPlayer:GetPropertyChangedSignal("Team"):Connect(clear) -- nor in the saloon
	Downloads.later(Downloads.MATCH, { poster.PaperLeft })
end

return StreakPosterController
