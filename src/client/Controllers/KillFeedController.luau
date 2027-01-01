--!strict
-- The kill feed (UI: adamtoal): killer, revolver, victim, at the top right. Text only, no panel.
-- Drives the hand-built StarterGui.KillFeed; the look lives there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript) :: any

local MAX_LINES, HOLD = 4, 5 -- lines at once, and seconds each one stays
local SLIDE, FADE = TweenInfo.new(0.22, Enum.EasingStyle.Quint), TweenInfo.new(0.4)
local TEXT_HEIGHT = 0.64 -- of a line
local GAP = 0.02 -- under what is above it, in screen heights
local PHONE_HEIGHT, PHONE_SCALE = 560, 1.6
local SEE_THROUGH, SHADOW = 0.2, 0.7 -- transparency of the names and gun, and of the dark edge behind the letters
local OWN, NO_TEAM = Color3.new(1, 1, 1), Color3.fromRGB(243, 227, 211)
local COLORS: { [string]: Color3 } = { Cowboys = Color3.fromRGB(255, 143, 118), Sheriffs = Color3.fromRGB(122, 204, 255) }

local inLobby = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("InLobby") :: ModuleScript) :: any

local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any

local KillFeedController = {}

local gui: any, feed: any
local lines: { any } = {} -- newest first

local function fade(line: any, info: TweenInfo, text: number, shadow: number)
	TweenService:Create(line.Gun, info, { ImageTransparency = text }):Play()
	for _, label in { line.Killer, line.Victim } do
		TweenService:Create(label, info, { TextTransparency = text }):Play()
		TweenService:Create(label.UIStroke, info, { Transparency = shadow }):Play()
	end
end

local function remove(line: any)
	local index = table.find(lines, line)
	if not index then return end
	table.remove(lines, index)
	fade(line, FADE, 1, 1)
	task.delay(FADE.Time, line.Destroy, line)
end

local function add(killer: any, victim: any)
	local line = gui.Line:Clone()
	for label, player in { [line.Killer] = killer, [line.Victim] = victim } :: { [any]: any } do
		label.Text = Participants.displayName(player)
		label.TextSize = feed.AbsoluteSize.Y / MAX_LINES * TEXT_HEIGHT
		label.TextColor3 = if player == Players.LocalPlayer then OWN else COLORS[Participants.colors(player) or ""] or NO_TEAM
	end
	line.Visible = true
	line.Parent = feed
	fade(line, SLIDE, SEE_THROUGH, SHADOW)
	table.insert(lines, 1, line)
	for i, other in lines do
		TweenService:Create(other, SLIDE, { Position = UDim2.fromScale(0, (i - 1) / MAX_LINES) }):Play()
	end
	if #lines > MAX_LINES then remove(lines[#lines]) end
	task.delay(HOLD, remove, line)
end

function KillFeedController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("KillFeed")
	feed = gui:WaitForChild("Feed")
	local scoreboard = playerGui:WaitForChild("Scoreboard") :: any
	local list, button = scoreboard:WaitForChild("List"), scoreboard:WaitForChild("PlayersButton")
	local back = list:WaitForChild("Back")
	local wanted = scoreboard:WaitForChild("Wanted") -- the top three of the Bounty mode
	local wantedBack = wanted:WaitForChild("Back")

	-- Sits where the player list starts in the saloon, on phones under the button. Under the list as long as that is still there.
	local height = feed.Size.Y.Scale
	local function fit()
		local screen = gui.Root
		if screen.AbsoluteSize.Y == 0 then return end
		local above = if list.Visible then back elseif wanted.Visible then wantedBack elseif button.Visible then button else nil
		local top = if above then (above.AbsolutePosition.Y + above.AbsoluteSize.Y - screen.AbsolutePosition.Y) / screen.AbsoluteSize.Y + GAP else list.Position.Y.Scale
		feed.Position = UDim2.fromScale(feed.Position.X.Scale, top)
		feed.Size = UDim2.fromScale(feed.Size.X.Scale, height * (if screen.AbsoluteSize.Y < PHONE_HEIGHT then PHONE_SCALE else 1) * PlayerSettings.get("HudSize"))
	end
	for _, item in { back, wantedBack, button, gui.Root } do
		item:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		item:GetPropertyChangedSignal("AbsolutePosition"):Connect(fit)
	end
	list:GetPropertyChangedSignal("Visible"):Connect(fit)
	button:GetPropertyChangedSignal("Visible"):Connect(fit)
	wanted:GetPropertyChangedSignal("Visible"):Connect(fit)
	PlayerSettings.follow("HudSize", fit)

	-- Hidden whenever the scoreboard is: behind the Loadout menu and the winner screen. Players can also switch it off.
	local function cover() gui.Enabled = scoreboard.Enabled end
	scoreboard:GetPropertyChangedSignal("Enabled"):Connect(cover)
	cover()

	Remotes.get("Eliminated").OnClientEvent:Connect(function(killer: any, victim: any)
		if killer and victim and not inLobby() and PlayerSettings.get("KillFeed") then add(killer, victim) end -- nil when one of them just left
	end)
end

return KillFeedController
