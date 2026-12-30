--!strict
-- The Challenges tab of the Rewards menu (UI: adamtoal): gun mastery, quests (daily quests and weekly bounties, a tab each), medal case and daily punch card on one page.
-- Drives the hand-built StarterGui.LevelRewards.Menu.Canvas.Challenges. The bounties, medals and punch card are drawn by
-- their own controllers; the gun is the one the player carries. LevelRewardsController shows the page and calls draw and render.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Controllers = Client:WaitForChild("Controllers")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Charms = require(Shared:WaitForChild("Config"):WaitForChild("Charms") :: ModuleScript) :: any
local Progress = require(Shared.Config:WaitForChild("Progress") :: ModuleScript) :: any
local Mastery = require(Shared:WaitForChild("Mastery") :: ModuleScript)
local BountyController = require(Controllers:WaitForChild("BountyController") :: ModuleScript) :: any
local MasteryController = require(Controllers:WaitForChild("MasteryController") :: ModuleScript) :: any
local MedalCaseController = require(Controllers:WaitForChild("MedalCaseController") :: ModuleScript) :: any
local PunchCardController = require(Controllers:WaitForChild("PunchCardController") :: ModuleScript) :: any
local Metal = require(script.Parent:WaitForChild("Metal") :: ModuleScript) :: any
local buttonFx = require(script.Parent:WaitForChild("ButtonFx") :: ModuleScript) :: any
local charmView = require(script.Parent:WaitForChild("CharmView") :: ModuleScript)

local CHARM_TALL = 0.95 -- studs a charm's picture shows

local ChallengesPage = {}

local player = Players.LocalPlayer
local page: any
local cards: { [string]: any } = {}
local rows: { [string]: any } = {} -- daily quests

local function gun(): string
	return (player:GetAttribute("EquippedRevolvers") or "Base") :: string
end

local function drawGun()
	local panel, name = page.Mastery.Inner, gun()
	local kills, hung = Mastery.get(player, name)
	local model = (ReplicatedStorage :: any).Assets.Revolvers[name]
	panel.GunName.Text = model:GetAttribute("DisplayName") or name
	Metal.dress(panel.GunName, model:GetAttribute("Rarity") or "Common", true)
	MasteryController.drawPicture(panel.Picture, name)
	local goal: any = nil
	for _, charm in Charms.List do
		local card, have = cards[charm.Id], kills >= charm.Kills
		if not have and goal == nil then goal = charm end
		card.Have.Enabled, card.NotYet.Enabled, card.Check.Visible, card.Ring.Visible = have, not have, have, hung == charm.Id
		card.Charm.ImageColor3 = if have then Color3.new(1, 1, 1) else MasteryController.NotYet
	end
	panel.Goal.Text = if goal then `Next charm: {goal.Name}` else "Every charm earned"
	panel.Bar.Label.Text = if goal then `{kills} / {goal.Kills} kills` else `{kills} kills`
	panel.Bar.Fill.Size, panel.Bar.Fill.Visible = UDim2.fromScale(if goal then kills / goal.Kills else 1, 1), kills > 0
end

local function drawDaily()
	for _, quest in Progress.Quests do
		local row, count = rows[quest.Id], math.clamp(player:GetAttribute("Quest_" .. quest.Id) or 0, 0, quest.Goal)
		local done = count == quest.Goal
		row.Bar.Label.Text = `{count} / {quest.Goal}`
		row.Bar.Fill.Size, row.Bar.Fill.Visible = UDim2.fromScale(count / quest.Goal, 1), count > 0
		row.Done.Enabled, row.NotYet.Enabled, row.Check.Visible = done, not done, done
	end
end

-- The tab of the quests panel: "Daily" or "Weekly".
function ChallengesPage.showQuests(name: string)
	for _, button in page.Quests.Tabs:GetChildren() do
		if button:IsA("GuiButton") then button.Lit.Visible = button.Name == name end
	end
	for _, list in page.Quests.Inner:GetChildren() do
		if list:IsA("GuiObject") then list.Visible = list.Name == name end
	end
end

function ChallengesPage.draw()
	drawGun()
	drawDaily()
	BountyController.draw(page.Quests.Inner.Weekly)
	MedalCaseController.draw()
end

-- Every frame while the page is on screen.
function ChallengesPage.render()
	page.Quests.Sub.Text = if page.Quests.Inner.Weekly.Visible then BountyController.timeLeft() else `New ones in {PunchCardController.timeLeft()}`
	PunchCardController.draw()
end

-- openMastery: shows the full Gun mastery screen for a gun.
function ChallengesPage.start(newPage: any, templates: any, openMastery: (string) -> ())
	page = newPage
	local inner = page.Mastery.Inner
	for i, charm in Charms.List do
		local card = templates.Charm:Clone()
		card.Name, card.Visible, card.LayoutOrder = charm.Id, true, i
		card.Position += UDim2.fromScale((i - 1) * templates.Charm:GetAttribute("Step"), 0)
		card.Goal.Text = `{charm.Kills} kills`
		card.Parent = inner
		charmView(card.Charm, charm.Id, CHARM_TALL, false, charm.Kills)
		card.Activated:Connect(function() MasteryController.hang(gun(), charm.Id) end)
		cards[charm.Id] = card
	end
	for i, quest in Progress.Quests do
		local row = templates.Quest:Clone()
		row.Name, row.Visible = quest.Id, true
		row.Position += UDim2.fromScale(0, (i - 1) * templates.Quest:GetAttribute("Step"))
		row.Label.Text, row.Reward.Text = quest.Text, `+{quest.Stars}`
		row.Icon.Image = (player.PlayerGui :: any):WaitForChild("Hud").Templates:GetAttribute(quest.Id) or ""
		row.Parent = page.Quests.Inner.Daily
		rows[quest.Id] = row
	end
	for _, button in page.Quests.Tabs:GetChildren() do
		if button:IsA("GuiButton") then button.Activated:Connect(function() ChallengesPage.showQuests(button.Name) end) end
	end
	ChallengesPage.showQuests("Daily")
	buttonFx(page.Mastery.AllGuns, function() openMastery(gun()) end)
	MedalCaseController.attach(page.Medals.Inner, templates.Medal, page.Medals.Sub, function() return `{MedalCaseController.found()} found` end)
	PunchCardController.attach(page.Punch.Inner, templates.Punch, page.Punch.Sub, "Miss a day? Nothing is lost")
end

return ChallengesPage
