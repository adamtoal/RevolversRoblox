--!strict
-- The weekly bounties screen (UI: adamtoal). Drives the hand-built StarterGui.Bounties; the look lives there.
-- Only shows them: ProgressService counts and pays. Which ones a week has: Shared/Bounties. Opened from the lobby HUD.
-- Pictures: a medal's own (Config/Medals), else the attribute with the bounty's Id on StarterGui.Hud.Templates.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Medals = require(Shared:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Bounties = require(Shared:WaitForChild("Bounties") :: ModuleScript)
local buttonFx = require(Client:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local lobbyScreen = require(Client.Ui:WaitForChild("LobbyScreen") :: ModuleScript) :: any

local DROP, DROP_STEP = 0.4, 0.09 -- seconds a poster takes to land, and from one to the next
local DROP_FROM, DROP_TURN = 0.12, 7 -- how far above its place it starts (heights of the board), and how much it is turned

local BountyController = {}

local player = Players.LocalPlayer
local gui: any, board: any
local open: () -> boolean
local rest: { [any]: { at: UDim2, turn: number } } = {}

-- "New ones in 3 days", or in hours on the last day.
function BountyController.timeLeft(): string
	local hours = math.ceil(Bounties.left(Workspace:GetServerTimeNow()) / 3600)
	local count, unit = hours, "hour"
	if hours > 24 then count, unit = math.ceil(hours / 24), "day" end
	return `New ones in {count} {unit}{if count == 1 then "" else "s"}`
end

local function picture(id: string): string
	for _, medal in Medals.List do if medal.Id == id then return medal.Image end end
	return (player.PlayerGui :: any).Hud.Templates:GetAttribute(id) or ""
end

-- newBoard: anything with Poster1 to Poster3 on it; without it the full-size board.
function BountyController.draw(newBoard: any?)
	local on = newBoard or board
	local week, counts = Bounties.read(player)
	if week == nil then return end
	for i, bounty in Bounties.of(week) do
		local poster, count = on["Poster" .. i], math.min(counts[i], bounty.Goal)
		poster.Icon.Image, poster.Label.Text, poster.Reward.Text = picture(bounty.Id), bounty.Text, `+{bounty.XP} XP`
		poster.Bar.Label.Text = `{count} / {bounty.Goal}`
		poster.Bar.Fill.Size, poster.Bar.Fill.Visible = UDim2.fromScale(count / bounty.Goal, 1), count > 0
		poster.Check.Visible = count >= bounty.Goal
	end
end

function BountyController.open()
	if Bounties.read(player) == nil or not open() then return end
	BountyController.draw()
	for i = 1, 3 do -- pinned up one after another
		local poster = board["Poster" .. i]
		local home = rest[poster]
		poster.Position, poster.Rotation = home.at, home.turn
		if GuiService.ReducedMotionEnabled then continue end
		poster.Position -= UDim2.fromScale(0, DROP_FROM)
		poster.Rotation += DROP_TURN * (if i % 2 == 0 then -1 else 1)
		TweenService:Create(poster, TweenInfo.new(DROP, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, (i - 1) * DROP_STEP), { Position = home.at, Rotation = home.turn }):Play()
	end
end

function BountyController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("Bounties")
	board = gui:WaitForChild("Canvas"):WaitForChild("Board")
	player.PlayerGui:WaitForChild("Hud"):WaitForChild("Templates")
	for i = 1, 3 do
		local poster = board:WaitForChild("Poster" .. i)
		rest[poster] = { at = poster.Position, turn = poster.Rotation }
	end
	local close
	open, close = lobbyScreen(gui, board.Close, function() board.Time.Text = BountyController.timeLeft() end)
	buttonFx(board.Close, close)
	player:GetAttributeChangedSignal("Bounties"):Connect(function() if gui.Enabled then BountyController.draw() end end)
end

return BountyController
