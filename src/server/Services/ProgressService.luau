--!strict
-- Levels, Stars, daily quests, weekly bounties and medal counts (adamtoal). XP only makes levels, Stars are only money: neither ever gives the other. Amounts and the attributes the HUD reads: Config/Progress.
-- Listens to what RoundService publishes: RoundKills and RoundDeaths on players, State and Winner on ReplicatedStorage.Round. MedalService reports medals.
-- Saved: data.progress = { xp, stars, day, quests = { [Id] = progress on that day }, week, bounties = { [Id] = progress in that week }, medals = { [Id] = how many ever }, dailyCase = day of the last punch, punches = how many on this punch card (CaseService; dailyCase is named after the free case that came before it), rewarded = level (RewardService), wins, bestStreak = for the profile, counted since 2026-12-29 }.
-- Everything here changes the player's data in memory without yielding; PlayerDataService saves it with the rest.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progress = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any
local KillPay = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KillPay") :: ModuleScript)
local Levels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Levels") :: ModuleScript) :: any
local MedalCounts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Medals") :: ModuleScript) :: any
local Medals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Quests = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Quests") :: ModuleScript)
local Round = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Round") :: ModuleScript)
local Standings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Standings") :: ModuleScript)
local vipTimes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Vip") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

local ProgressService = {}

local seenKills: { [Player]: number } = {} -- of RoundKills, already rewarded. Plain table, cleared on leave

function ProgressService.today(): number
	return Quests.day(os.time())
end

-- The saved progress, with anything missing filled in and the quests of an earlier day and bounties of an earlier week cleared.
function ProgressService.of(data: any): any
	if type(data.progress) ~= "table" then data.progress = {} end
	local progress = data.progress
	for _, name in { "xp", "stars", "day", "week", "dailyCase", "punches", "rewarded", "wins", "bestStreak" } do
		if type(progress[name]) ~= "number" then progress[name] = 0 end
	end
	local today = ProgressService.today()
	if progress.day < today or type(progress.quests) ~= "table" then
		progress.day, progress.quests = today, {}
	end
	local week = Quests.week(os.time())
	if progress.week < week or type(progress.bounties) ~= "table" then
		progress.week, progress.bounties = week, {}
	end
	if type(progress.medals) ~= "table" then progress.medals = {} end
	return progress
end

-- Stars that Robux were paid for, by this player or by who gave them: see the top of ShopService for what paidStars does.
function ProgressService.addBought(player: Player, data: any, count: number)
	ProgressService.of(data).stars += count
	data.paidStars = true
	ProgressService.publish(player)
end

-- Shows the player what is in their data. Level goes last: the HUD waits for it.
function ProgressService.publish(player: Player)
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local progress = ProgressService.of(profile.data)
	player:SetAttribute("Stars", progress.stars)
	player:SetAttribute("Punches", progress.punches)
	player:SetAttribute("PunchDay", progress.dailyCase)
	player:SetAttribute("Quests", Quests.write(progress.day, Quests.daily(progress.day), progress.quests))
	player:SetAttribute("Bounties", Quests.write(progress.week, Quests.weekly(progress.week), progress.bounties))
	local medals, folder = 0, player:FindFirstChild(MedalCounts.FOLDER) :: Instance
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = MedalCounts.FOLDER
		folder.Parent = player
	end
	for _, medal in Medals.List do
		local count = progress.medals[medal.Id] or 0
		folder:SetAttribute(medal.Id, count)
		medals += count
	end
	player:SetAttribute("Medals", medals) -- how many in all: tells the screens that something changed
	player:SetAttribute("Wins", progress.wins)
	player:SetAttribute("BestStreak", progress.bestStreak)
	player:SetAttribute("XP", progress.xp)
	player:SetAttribute("Level", (Levels.of(progress.xp)))
end

type Counts = { [string]: number } -- by the Id of a quest or bounty
type Earned = { xp: number, stars: number, counts: Counts } -- counts: what was done, for the quests and bounties

-- Moves each goal on, never past its end. Returns the ones this finished.
local function advance(goals: { any }, saved: Counts, counts: Counts): { any }
	local finished = {}
	for _, goal in goals do
		local had = saved[goal.Id] or 0
		local has = math.max(had, math.min(had + (counts[goal.Id] or 0), goal.Goal))
		if had < goal.Goal and has == goal.Goal then table.insert(finished, goal) end
		saved[goal.Id] = has
	end
	return finished
end

-- For the winner screen: what this round paid, by what it was for.
local function addToRound(player: Player, name: string, amount: number)
	player:SetAttribute(name, ((player:GetAttribute(name) or 0) :: number) + amount)
end

-- Adds what was earned, and pays for the quests and bounties it finished.
local function earn(player: Player, earned: Earned)
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local progress = ProgressService.of(profile.data)
	progress.xp += earned.xp
	progress.stars += earned.stars
	progress.wins += earned.counts.Wins or 0
	for _, quest in advance(Quests.daily(progress.day), progress.quests, earned.counts) do
		progress.stars += quest.Stars
		addToRound(player, "RoundQuestStars", quest.Stars)
	end
	for _, bounty in advance(Quests.weekly(progress.week), progress.bounties, earned.counts) do
		progress.xp += bounty.XP
		addToRound(player, "RoundBountyXP", bounty.XP)
	end
	PlayerDataService.markDirty(player)
	ProgressService.publish(player)
end

-- Medals pay nothing themselves, but go in the medal case and may count for a bounty.
function ProgressService.medals(player: Player, ids: { string })
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local saved, counts: Counts = ProgressService.of(profile.data).medals, { Medals = #ids }
	for _, id in ids do
		saved[id] = (saved[id] or 0) + 1
		counts[id] = 1
	end
	earn(player, { xp = 0, stars = 0, counts = counts })
end

local function onKills(player: Player)
	local kills = (player:GetAttribute("RoundKills") or 0) :: number
	local new = kills - (seenKills[player] or 0) -- below zero when a new round starts
	seenKills[player] = kills
	if new <= 0 then return end
	local streak, xp, stars = (player:GetAttribute("Streak") or 0) :: number, 0, 0
	for back = new - 1, 0, -1 do -- usually one; each pays for the streak it was part of
		local moreXP, moreStars = KillPay.of(player, streak - back)
		xp += moreXP
		stars += moreStars
	end
	if PlayerDataService.get(player) then
		addToRound(player, "RoundKillXP", xp)
		addToRound(player, "RoundKillStars", stars)
	end
	earn(player, { xp = xp, stars = stars, counts = { Kills = new } })
end

local function onStreak(player: Player)
	local profile, streak = PlayerDataService.get(player), (player:GetAttribute("RoundStreak") or 0) :: number
	if profile == nil or streak <= ProgressService.of(profile.data).bestStreak then return end
	profile.data.progress.bestStreak = streak
	PlayerDataService.markDirty(player)
	player:SetAttribute("BestStreak", streak)
end

-- ponytail: two people can still farm this together; add a per-day cap on match rewards if that shows up.
local function onMatchEnd(winner: string)
	for _, player in Players:GetPlayers() do
		-- Bots fill every match, so anyone could stand around in one: finishing or winning only pays someone who fought.
		-- No team: they left the match.
		if player.Team == nil or ((player:GetAttribute("RoundKills") or 0) :: number) < Progress.MatchKills then continue end
		local won = player.Team ~= nil and (player.Team :: Team).Name == winner
		local xp, stars = if won then Progress.WinXP else 0, if won then Progress.WinStars else 0
		if Round.alone() and player.Team then
			local place = Standings.place(player)
			if place == 1 and winner == "Draw" then place = 2 end
			local paid = Progress.Places[place]
			won, xp, stars = paid ~= nil, if paid then paid.XP else 0, if paid then paid.Stars else 0
			player:SetAttribute("RoundPlace", if paid then place else nil)
		end
		player:SetAttribute("RoundBonus", if won then "Win" else "Played")
		local matchXP, first = (Progress.MatchXP + xp) * vipTimes(player), 0
		local profile = PlayerDataService.get(player)
		if profile then -- only the first match can still be below that level
			first = math.max(Levels.total(Progress.FirstMatchLevel) - ProgressService.of(profile.data).xp - matchXP, 0)
			if first > 0 then player:SetAttribute("RoundFirstXP", first) end
		end
		earn(player, {
			xp = matchXP + first,
			stars = (Progress.MatchStars + stars) * vipTimes(player),
			counts = { Matches = 1, Wins = if won then 1 else 0 },
		})
	end
end

function ProgressService.start()
	local function watch(player: Player)
		seenKills[player] = (player:GetAttribute("RoundKills") or 0) :: number
		player:GetAttributeChangedSignal("RoundKills"):Connect(function() onKills(player) end)
		player:GetAttributeChangedSignal("RoundStreak"):Connect(function() onStreak(player) end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do watch(player) end
	Players.PlayerRemoving:Connect(function(player) seenKills[player] = nil end)
	PlayerDataService.onLoaded(ProgressService.publish)

	task.spawn(function() -- a new day: new quests and a new punch, on Mondays new bounties
		while true do
			task.wait(Quests.dayLeft(os.time()) + 1)
			for _, player in Players:GetPlayers() do ProgressService.publish(player) end
		end
	end)

	local round = ReplicatedStorage:WaitForChild("Round")
	local startedAt = math.huge
	round:GetAttributeChangedSignal("State"):Connect(function()
		local state = round:GetAttribute("State")
		if state == "Playing" then
			startedAt = os.clock()
			for _, player in Players:GetPlayers() do -- for the winner screen: what this round paid
				player:SetAttribute("RoundBonus", nil)
				player:SetAttribute("RoundPlace", nil)
				player:SetAttribute("RoundKillXP", nil)
				player:SetAttribute("RoundKillStars", nil)
				player:SetAttribute("RoundQuestStars", nil)
				player:SetAttribute("RoundBountyXP", nil)
				player:SetAttribute("RoundFirstXP", nil)
			end
		elseif state == "Ended" then
			if os.clock() - startedAt >= Progress.MinMatchTime then onMatchEnd(round:GetAttribute("Winner") :: string) end
			startedAt = math.huge
		end
	end)
end

return ProgressService
