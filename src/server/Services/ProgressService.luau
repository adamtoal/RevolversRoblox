--!strict
-- Levels, Stars and daily quests (adamtoal). XP only makes levels, Stars are only money: neither ever gives the other. Amounts and the attributes the HUD reads: Config/Progress.
-- Only listens to what RoundService publishes: RoundKills and RoundDeaths on players, State and Winner on ReplicatedStorage.Round.
-- Saved: data.progress = { xp, stars, day, quests = { [Id] = progress on that day }, dailyCase = day (CaseService), rewarded = level (RewardService) }.
-- Everything here changes the player's data in memory without yielding; PlayerDataService saves it with the rest.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progress = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any
local Levels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Levels") :: ModuleScript) :: any
local Round = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Round") :: ModuleScript)
local Standings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Standings") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

local ProgressService = {}

local seenKills: { [Player]: number } = {} -- of RoundKills, already rewarded. Plain table, cleared on leave

function ProgressService.today(): number
	return os.time() // Progress.DaySeconds
end

-- The saved progress, with anything missing filled in and the quests of an earlier day cleared.
function ProgressService.of(data: any): any
	if type(data.progress) ~= "table" then data.progress = {} end
	local progress = data.progress
	for _, name in { "xp", "stars", "day", "dailyCase", "rewarded" } do
		if type(progress[name]) ~= "number" then progress[name] = 0 end
	end
	local today = ProgressService.today()
	if progress.day < today or type(progress.quests) ~= "table" then
		progress.day, progress.quests = today, {}
	end
	return progress
end

-- Shows the player what is in their data. Level goes last: the HUD waits for it.
function ProgressService.publish(player: Player)
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local progress = ProgressService.of(profile.data)
	player:SetAttribute("Stars", progress.stars)
	player:SetAttribute("DailyCase", progress.dailyCase)
	for _, quest in Progress.Quests do
		player:SetAttribute("Quest_" .. quest.Id, progress.quests[quest.Id] or 0)
	end
	player:SetAttribute("XP", progress.xp)
	player:SetAttribute("Level", (Levels.of(progress.xp)))
end

type Earned = { xp: number, stars: number, quests: { [string]: number } } -- quests: how much further each one is

-- Adds what was earned, and pays for the quests it finished.
local function earn(player: Player, earned: Earned)
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local progress = ProgressService.of(profile.data)
	progress.xp += earned.xp
	progress.stars += earned.stars
	for _, quest in Progress.Quests do
		local had = progress.quests[quest.Id] or 0
		local has = math.min(had + (earned.quests[quest.Id] or 0), quest.Goal)
		if had < quest.Goal and has == quest.Goal then
			progress.stars += quest.Stars
			player:SetAttribute("RoundQuestStars", ((player:GetAttribute("RoundQuestStars") or 0) :: number) + quest.Stars)
		end
		progress.quests[quest.Id] = math.max(had, has)
	end
	PlayerDataService.markDirty(player)
	ProgressService.publish(player)
end

local function onKills(player: Player)
	local kills = (player:GetAttribute("RoundKills") or 0) :: number
	local new = kills - (seenKills[player] or 0) -- below zero when a new round starts
	seenKills[player] = kills
	if new > 0 then earn(player, { xp = new * Progress.KillXP, stars = new * Progress.KillStars, quests = { Kills = new } }) end
end

-- ponytail: two people can still farm this together; add a per-day cap on match rewards if that shows up.
local function onMatchEnd(winner: string)
	for _, player in Players:GetPlayers() do
		-- Bots fill every match, so anyone could stand around in one: finishing or winning only pays someone who fought.
		-- No team: they left the match.
		if player.Team == nil or ((player:GetAttribute("RoundKills") or 0) :: number) < Progress.MatchKills then continue end
		local won = player.Team ~= nil and (player.Team :: Team).Name == winner
		local xp, stars = if won then Progress.WinXP else 0, if won then Progress.WinStars else 0
		if Round.mode() == "FreeForAll" and player.Team then
			local place = Standings.place(player)
			if place == 1 and winner == "Draw" then place = 2 end
			local paid = Progress.Places[place]
			won, xp, stars = paid ~= nil, if paid then paid.XP else 0, if paid then paid.Stars else 0
			player:SetAttribute("RoundPlace", if paid then place else nil)
		end
		player:SetAttribute("RoundBonus", if won then "Win" else "Played")
		earn(player, {
			xp = Progress.MatchXP + xp,
			stars = Progress.MatchStars + stars,
			quests = { Matches = 1, Wins = if won then 1 else 0 },
		})
	end
end

function ProgressService.start()
	local function watch(player: Player)
		seenKills[player] = (player:GetAttribute("RoundKills") or 0) :: number
		player:GetAttributeChangedSignal("RoundKills"):Connect(function() onKills(player) end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do watch(player) end
	Players.PlayerRemoving:Connect(function(player) seenKills[player] = nil end)
	PlayerDataService.onLoaded(ProgressService.publish)

	task.spawn(function() -- a new day: new quests and a new free case
		while true do
			task.wait(Progress.DaySeconds - os.time() % Progress.DaySeconds + 1)
			for _, player in Players:GetPlayers() do ProgressService.publish(player) end
		end
	end)

	local round = ReplicatedStorage:WaitForChild("Round")
	local startedAt = math.huge
	round:GetAttributeChangedSignal("State"):Connect(function()
		local state = round:GetAttribute("State")
		if state == "Playing" then
			startedAt = os.clock()
			for _, player in Players:GetPlayers() do -- for the winner screen: what this round paid besides the kills
				player:SetAttribute("RoundBonus", nil)
				player:SetAttribute("RoundPlace", nil)
				player:SetAttribute("RoundQuestStars", nil)
			end
		elseif state == "Ended" then
			if os.clock() - startedAt >= Progress.MinMatchTime then onMatchEnd(round:GetAttribute("Winner") :: string) end
			startedAt = math.huge
		end
	end)
end

return ProgressService
