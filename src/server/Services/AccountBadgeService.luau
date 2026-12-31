--!strict
-- Gives out the Roblox badges of Config/Badges. Looks at what the other services publish on each player (Config/Progress, Shared/Mastery),
-- once their data has loaded and whenever it changes, so whoever earned one before it existed gets it the next time they join.
-- Studio only prints: Roblox gives no badges there.

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Badges") :: ModuleScript)
local MedalCounts = require(Shared:WaitForChild("Medals") :: ModuleScript) :: any
local Medals = require(Shared.Config:WaitForChild("Medals") :: ModuleScript) :: any
local Progress = require(Shared.Config:WaitForChild("Progress") :: ModuleScript) :: any
local Quests = require(Shared:WaitForChild("Quests") :: ModuleScript)
local isAdmin = require(Shared:WaitForChild("Admin") :: ModuleScript)

local STUDIO = RunService:IsStudio()
local WATCHED = { Level = true, Wins = true, BestStreak = true, Medals = true, Bounties = true, Punches = true, RoundKills = true }

local AccountBadgeService = {}

local have: { [Player]: { [string]: boolean } } = {} -- by the name in Config/Badges.List; also what is being given. Cleared on leave, like all of these
local looking: { [Player]: boolean } = {}

local function give(player: Player, name: string)
	local mine, badge = have[player], Config.List[name]
	if mine == nil or mine[name] then return end
	mine[name] = true
	if STUDIO then
		print(`[Badges] {player.Name}: {badge.Name}`)
		return
	elseif badge.BadgeId == 0 then
		return
	end
	task.spawn(function()
		for try = 1, Config.Tries do
			local ok, result = pcall(BadgeService.AwardBadgeAsync, BadgeService, player.UserId, badge.BadgeId)
			if ok then
				if not result then warn(`[Badges] Roblox didn't give {badge.Name}`) end -- switched off, or they had it
				return
			end
			warn(`[Badges] {badge.Name}: {result}`)
			task.wait(Config.TryAgain * try)
			if player.Parent == nil then return end
		end
	end)
end

local function atLeast(player: Player, goals: { [string]: number }, count: number)
	for name, goal in goals do if count >= goal then give(player, name) end end
end

local function number(player: Player, name: string): number return (player:GetAttribute(name) or 0) :: number end

local function look(player: Player)
	if have[player] == nil or player:GetAttribute("Level") == nil then return end
	atLeast(player, Config.Levels, number(player, "Level"))
	atLeast(player, Config.Wins, number(player, "Wins"))
	atLeast(player, Config.Streaks, number(player, "BestStreak"))

	local kills, most = 0, 0
	local guns = player:FindFirstChild("Mastery")
	for _, gun in if guns then guns:GetChildren() else {} do
		local count = (gun :: IntValue).Value
		kills += count
		most = math.max(most, count)
	end
	atLeast(player, Config.Kills, kills)
	if kills > 0 or number(player, "RoundKills") > 0 then give(player, "QuickDraw") end
	if most >= Config.OneGun then give(player, "OneTrueGun") end

	local found = 0
	for _, medal in Medals.List do if MedalCounts.count(player, medal.Id) > 0 then found += 1 end end
	if found >= #Medals.List then give(player, "MedalCase") end

	local _, bounties, counts = Quests.readWeekly(player)
	for i, bounty in bounties do if (counts[i] or 0) >= bounty.Goal then give(player, "BountyCollected") end end
	if number(player, "Punches") >= #Progress.PunchCard then give(player, "Regular") end
end

-- A moment later, so everything one kill or match changed is there; and once, not for every attribute.
local function lookSoon(player: Player)
	if looking[player] then return end
	looking[player] = true
	task.defer(function()
		looking[player] = nil
		look(player)
	end)
end

-- Whoever is in the server with the owner. Someone counts once their data has loaded, so nobody who is about to be sent to another server (ArrivalService).
local function meetOwner()
	local here = {}
	local owner = false
	for player in have do
		if player:GetAttribute("Level") == nil then continue end
		if isAdmin(player) then owner = true else table.insert(here, player) end
	end
	if owner then for _, player in here do give(player, "MetTheOwner") end end
end

-- ShotService, for every elimination while a round is played.
function AccountBadgeService.onKill(killer: Instance, victim: Instance)
	if killer:IsA("Player") and victim:IsA("Player") and killer ~= victim and isAdmin(victim) then give(killer, "TookDownTheOwner") end
end

local function add(player: Player)
	player.AttributeChanged:Connect(function(name: string)
		if name == "Level" then meetOwner() end
		if WATCHED[name] then lookSoon(player) end
		-- ProgressService sets it when a match ends, for who fought in it.
		if name == "RoundBonus" and player:GetAttribute(name) and player:GetAttribute("Party") then give(player, "RideTogether") end
	end)
	local mine: { [string]: boolean } = {}
	if not STUDIO then
		local names: { [number]: string }, ids = {}, {}
		for name, badge in Config.List do
			if badge.BadgeId == 0 then continue end
			names[badge.BadgeId] = name
			table.insert(ids, badge.BadgeId)
		end
		if #ids > 0 then
			local ok, owned = pcall(BadgeService.GetUserBadgesAsync, BadgeService, player.UserId, ids)
			if ok then for _, badge in owned do if names[badge.BadgeId] then mine[names[badge.BadgeId]] = true end end end -- else it tries them all; Roblox gives none twice
		end
		if player.Parent == nil then return end
	end
	have[player] = mine
	give(player, "Welcome")
	look(player)
	meetOwner()
end

function AccountBadgeService.start()
	Players.PlayerRemoving:Connect(function(player) have[player], looking[player] = nil, nil end)
	Players.PlayerAdded:Connect(add)
	for _, player in Players:GetPlayers() do task.spawn(add, player) end
end

return AccountBadgeService
