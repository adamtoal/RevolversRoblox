--!strict
-- The weekly bounties (UI: adamtoal). Drawn on the Challenges page (Ui/ChallengesPage).
-- Only shows them: ProgressService counts and pays. Which ones a week has: Shared/Quests.
-- Pictures: a medal's own (Config/Medals), else the attribute with the bounty's Id on StarterGui.Hud.Templates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Medals = require(Shared:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Quests = require(Shared:WaitForChild("Quests") :: ModuleScript)
local progressBar = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("ProgressBar") :: ModuleScript) :: any

local BountyController = {}

local player = Players.LocalPlayer

-- "New ones in 3 days", or in hours on the last day.
function BountyController.timeLeft(): string
	local hours = math.ceil(Quests.weekLeft(Workspace:GetServerTimeNow()) / 3600)
	local count, unit = hours, "hour"
	if hours > 24 then count, unit = math.ceil(hours / 24), "day" end
	return `New ones in {count} {unit}{if count == 1 then "" else "s"}`
end

-- Of a daily quest or a bounty.
function BountyController.picture(quest: Quests.Quest): string
	local id = quest.Picture or quest.Id
	for _, medal in Medals.List do if medal.Id == id then return medal.Image end end
	return (player.PlayerGui :: any).Hud.Templates:GetAttribute(id) or ""
end

-- board: anything with Poster1 to Poster5 on it.
function BountyController.draw(board: any)
	local week, bounties, counts = Quests.readWeekly(player)
	if week == nil then return end
	for i, bounty in bounties do
		local poster, count = board["Poster" .. i], math.min(counts[i] or 0, bounty.Goal)
		poster.Icon.Image, poster.Label.Text, poster.Reward.Text = BountyController.picture(bounty), bounty.Text, `+{bounty.XP} XP`
		poster.Bar.Label.Text = `{count} / {bounty.Goal}`
		progressBar(poster.Bar.Fill, count / bounty.Goal)
		poster.Check.Visible = count >= bounty.Goal
	end
end

return BountyController
