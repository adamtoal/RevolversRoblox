--!strict
-- The weekly bounties (UI: adamtoal). Drawn on the Challenges page (Ui/ChallengesPage).
-- Only shows them: ProgressService counts and pays. Which ones a week has: Shared/Bounties.
-- Pictures: a medal's own (Config/Medals), else the attribute with the bounty's Id on StarterGui.Hud.Templates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Medals = require(Shared:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Bounties = require(Shared:WaitForChild("Bounties") :: ModuleScript)

local BountyController = {}

local player = Players.LocalPlayer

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

-- board: anything with Poster1 to Poster3 on it.
function BountyController.draw(board: any)
	local week, counts = Bounties.read(player)
	if week == nil then return end
	for i, bounty in Bounties.of(week) do
		local poster, count = board["Poster" .. i], math.min(counts[i], bounty.Goal)
		poster.Icon.Image, poster.Label.Text, poster.Reward.Text = picture(bounty.Id), bounty.Text, `+{bounty.XP} XP`
		poster.Bar.Label.Text = `{count} / {bounty.Goal}`
		poster.Bar.Fill.Size, poster.Bar.Fill.Visible = UDim2.fromScale(count / bounty.Goal, 1), count > 0
		poster.Check.Visible = count >= bounty.Goal
	end
end

return BountyController
