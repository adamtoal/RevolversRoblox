--!strict
-- The round loop: Lobby -> Countdown -> Playing -> Ended -> Lobby.
-- State lives in attributes on ReplicatedStorage.Round (see Shared/Round), so clients just read it.
--   Only players with a team take part: the others joined during a match, or were in a menu as it started, and wait in the lobby (SpawnService).
--   Lobby: players are in the lobby without guns (SpawnService, MapService). Lasts until
--     Match.LobbyMinPlayers are on teams, which are evened out.
--   Countdown: Match.Countdown seconds in the lobby with the map vote (MapService) open; then the winning
--     map loads, and everyone with a team respawns at their team's spawns there with a revolver.
--     The match waits until all of them have the map (MapReady) and nobody is still joining, at most Match.MapLoadWait, so it starts for everyone at once.
--     They stand still for Match.IntroTime first (Waiting), while the camera shows the map and it counts down.
--   Playing: each elimination is one point for the killer's team (addKill, from ShotService).
--     Ends at once when a team, or in Free-for-All someone, reaches Match.ScoreCap (they win), or after
--     Match.RoundDuration seconds (more kills wins, in Bounty the highest bounty; equal scores are a draw). The vote picks the mode (MapService).
--   Ended: firing and abilities are frozen (Shared/Round.frozen), the winner is shown for
--     Match.IntermissionDuration seconds, then everyone goes back to the lobby.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bounties = require(Shared:WaitForChild("Config"):WaitForChild("Bounty") :: ModuleScript)
local Match = require(Shared:WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local WinnerShows = require(Shared:WaitForChild("Config"):WaitForChild("WinnerShows") :: ModuleScript)
local Bounty = require(Shared:WaitForChild("Bounty") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Standings = require(Shared:WaitForChild("Standings") :: ModuleScript)
local SpawnService = require(script.Parent:WaitForChild("SpawnService") :: ModuleScript)
local MapService = require(script.Parent:WaitForChild("MapService") :: ModuleScript)

local TEAM_NAMES = { "Cowboys", "Sheriffs" }

local RoundService = {}

local folder: Folder
local hasMap: { [Player]: boolean } = {} -- only while the match waits for everyone to have the map

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function setState(state: Round.State, duration: number?)
	folder:SetAttribute("State", state)
	folder:SetAttribute("EndsAt", if duration then now() + duration else 0)
	print(`[RoundService] {state}`)
end

local function teamCounts(): { [string]: number }
	local counts = { Cowboys = 0, Sheriffs = 0 }
	for _, who in Participants.all() do
		local team = Participants.team(who)
		if team and counts[team] then
			counts[team] += 1
		end
	end
	return counts
end

-- Bots count, and a running match goes on with only bots while the real players are in the saloon (user).
local function enoughPlayers(): boolean
	local counts = teamCounts()
	if counts.Cowboys + counts.Sheriffs < Match.LobbyMinPlayers then return false end
	if RoundService.isPlaying() and Round.alone() then return true end
	return counts.Cowboys > 0 and counts.Sheriffs > 0
end

-- Before a match: everyone gets a team first, evened out, so two players who ended up on one team can still start.
local function canStart(): boolean
	SpawnService.fillTeams()
	for _, player in Players:GetPlayers() do
		if player.Team then return enoughPlayers() end
	end
	return false -- nobody has loaded yet
end

local function score(team: string): number
	return folder:GetAttribute(`{team}Score`) or 0
end

-- Who is ahead: a team, without teams someone's Participants.id, or "Draw".
local function leader(): string
	if Round.alone() then
		local first = Standings.leader()
		return if first then Participants.id(first) else "Draw"
	end
	local cowboys, sheriffs = score("Cowboys"), score("Sheriffs")
	if cowboys > sheriffs then
		return "Cowboys"
	elseif sheriffs > cowboys then
		return "Sheriffs"
	end
	return "Draw"
end

-- The team, or in Free-for-All the one, at the cap, or nil.
local function capReached(): string?
	if Round.mode() == "Bounty" then return nil end
	if Round.alone() then
		local first = Standings.list()[1]
		return if first and Standings.kills(first) >= Match.ScoreCap.FreeForAll then Participants.id(first) else nil
	end
	for _, team in TEAM_NAMES do
		if score(team) >= Match.ScoreCap.TeamDeathmatch then
			return team
		end
	end
	return nil
end

-- Waits a frame at a time until the state's timer runs out or stop() returns true.
-- Returns true if it stopped early.
local function waitState(stop: (() -> boolean)?): boolean
	local endsAt = folder:GetAttribute("EndsAt") :: number
	while endsAt == 0 or now() < endsAt do
		if stop and stop() then
			return true
		end
		RunService.Heartbeat:Wait()
	end
	return false
end

-- Respawns everyone at once and returns when all of them are done (each spawn can wait up to
-- Match.SpawnStreamTimeout for its spot to stream in), so the map is never removed under anyone.
-- Streak: kills in a row without dying, right now (AuraController draws it). Zero again with every new character.
-- Round stats on each player, for the winner screen: RoundKills, RoundDeaths and RoundStreak (best kills in
-- a row without dying). Zero at each round start and on joining; they stay until the next round starts.
local function resetStats(player: Participants.Participant)
	player:SetAttribute("RoundKills", 0)
	player:SetAttribute("RoundDeaths", 0)
	player:SetAttribute("RoundStreak", 0)
	player:SetAttribute("Streak", 0)
	player:SetAttribute("Bounty", Bounties.Start)
	player:SetAttribute("BountyBest", Bounties.Start)
	player:SetAttribute("BountyBefore", Bounties.Start)
end

-- A place the camera goes to, a CFrame attribute on the map: have it streamed in on every device. WinnerSpot is where the
-- winner screen poses the winners, FlyTo is on the flight before the match.
local function streamSpot(name: string)
	local map = Workspace:FindFirstChild("Map")
	local spot = map and map:GetAttribute(name)
	if typeof(spot) ~= "CFrame" then return end
	for _, player in Players:GetPlayers() do
		if player.Team == nil then continue end
		task.spawn(pcall, player.RequestStreamAroundAsync, player, spot.Position, Match.SpawnStreamTimeout)
	end
end

local function respawnEveryone()
	local pending = 0
	for _, player in Participants.all() do
		-- Players still loading are spawned by SpawnService once they've loaded.
		if Participants.team(player) and (Participants.isBot(player) or player.Presence == Enum.PlayerPresence.Connected) then
			pending += 1
			task.spawn(function()
				local ok, problem = pcall(SpawnService.spawn, player)
				if not ok then
					warn(`[RoundService] Respawning {player.Name} failed: {problem}`)
				end
				pending -= 1
			end)
		end
	end
	while pending > 0 do
		task.wait()
	end
end

-- Someone in the match doesn't have the map yet, or someone is still joining the game: they are put in the match too.
local function someoneLoading(): boolean
	for _, player in Players:GetPlayers() do
		if SpawnService.isJoining(player) or player.Team and not hasMap[player] then return true end
	end
	return false
end

local function runRound()
	if folder:GetAttribute("State") ~= "Lobby" then
		setState("Lobby")
	end
	waitState(canStart)

	-- The map vote is only open during the countdown, so the vote sign shows only once a match can start.
	SpawnService.clearSittingOut()
	MapService.openVote()
	setState("Countdown", Match.Countdown)
	if waitState(function()
		return not canStart()
	end) then
		MapService.closeVote()
		return -- someone left: back to the lobby
	end
	task.wait(Match.StartHold)
	-- Nobody is pulled out of a menu. Bots start without them; with too few bots (admin menu) the match waits for
	-- someone to press Play.
	while not SpawnService.holdMenus() do
		RunService.Heartbeat:Wait()
		if canStart() then continue end
		MapService.closeVote()
		return
	end

	for _, team in TEAM_NAMES do
		folder:SetAttribute(`{team}Score`, 0)
	end
	for _, who in Participants.all() do
		resetStats(who)
	end
	folder:SetAttribute("Winner", "")
	table.clear(hasMap)
	MapService.loadWinner()
	local giveUp = now() + Match.MapLoadWait
	local wait = Match.OpenLead + Match.EnterTime + Match.IntroTime
	folder:SetAttribute("StartsAt", 0)
	folder:SetAttribute("Waiting", true)
	setState("Playing", Match.MapLoadWait + wait + Match.RoundDuration[Round.mode()])
	streamSpot("FlyTo")
	SpawnService.planStart()
	respawnEveryone()
	while someoneLoading() and now() < giveUp and enoughPlayers() do RunService.Heartbeat:Wait() end
	table.clear(hasMap)

	-- Everyone has the map: one start time for all of them.
	local startsAt = now() + wait
	folder:SetAttribute("StartsAt", startsAt)
	folder:SetAttribute("EndsAt", startsAt + Match.RoundDuration[Round.mode()])
	for _, who in Participants.all() do
		local character = Participants.character(who)
		if character and character:GetAttribute("Armed") then character:SetAttribute("ShowOffFrom", time() + SpawnService.flickWait()) end
	end
	while now() < startsAt and enoughPlayers() do RunService.Heartbeat:Wait() end
	folder:SetAttribute("Waiting", false)
	waitState(function()
		return capReached() ~= nil or not enoughPlayers()
	end)

	local winner = capReached() or leader()
	folder:SetAttribute("Winner", winner)
	folder:SetAttribute("Show", (folder:GetAttribute("Show") :: number) % #WinnerShows.Order + 1) -- everyone sees the same one
	setState("Ended", Match.IntermissionDuration)
	streamSpot("WinnerSpot")
	print(`[RoundService] Result: {Round.mode()}, {if winner == "Draw" then "Draw" else winner .. " won"} (Cowboys {score("Cowboys")} - Sheriffs {score("Sheriffs")})`)
	waitState()

	-- Back to the lobby, without guns.
	setState("Lobby")
	respawnEveryone()
	MapService.unload()
end

-- Kills only score while a round is being played.
function RoundService.isPlaying(): boolean
	return folder ~= nil and folder:GetAttribute("State") == "Playing"
end

-- Called by ShotService for every elimination: one point to the killer's team, and the round stats of
-- both players (for the winner screen), only while Playing.
-- Reaching the cap ends the round on the next frame (runRound is watching capReached).
-- In Bounty it also returns what the medals need to know.
function RoundService.addKill(killer: Participants.Participant, victim: Participants.Participant): Bounty.Kill?
	local team = Participants.team(killer)
	if not RoundService.isPlaying() or team == nil or not table.find(TEAM_NAMES, team) then return nil end
	local bounties = Round.mode() == "Bounty"
	local ledBefore = if bounties then Standings.leader() else nil
	folder:SetAttribute(`{team}Score`, score(team) + 1)

	local streak = ((killer:GetAttribute("Streak") or 0) :: number) + 1
	killer:SetAttribute("Streak", streak)
	killer:SetAttribute("RoundStreak", math.max((killer:GetAttribute("RoundStreak") or 0) :: number, streak))
	killer:SetAttribute("RoundKills", ((killer:GetAttribute("RoundKills") or 0) :: number) + 1) -- after the streak: it decides what the kill pays (ProgressService)
	local deaths = (victim:GetAttribute("RoundDeaths") or 0) :: number
	victim:SetAttribute("RoundDeaths", deaths + 1)
	victim:SetAttribute("Streak", 0)
	if not bounties then return nil end

	local from, took = Bounty.of(killer), Bounty.of(victim)
	local to = from + Bounty.pay(streak)
	killer:SetAttribute("Bounty", to)
	killer:SetAttribute("BountyBest", math.max((killer:GetAttribute("BountyBest") or 0) :: number, to))
	victim:SetAttribute("BountyBefore", took)
	victim:SetAttribute("Bounty", Bounty.afterDeath(took))
	return {
		lead = ledBefore ~= killer and Standings.leader() == killer, leaderDown = ledBefore == victim, took = took, from = from, to = to,
		late = (folder:GetAttribute("EndsAt") :: number) - now() <= Bounties.LastCall,
	}
end

function RoundService.start()
	local newFolder = Instance.new("Folder")
	newFolder.Name = Round.FOLDER_NAME
	for _, team in TEAM_NAMES do
		newFolder:SetAttribute(`{team}Score`, 0)
	end
	newFolder:SetAttribute("Winner", "")
	newFolder:SetAttribute("Show", math.random(#WinnerShows.Order))
	newFolder:SetAttribute("Mode", "TeamDeathmatch")
	newFolder:SetAttribute("State", "Lobby")
	newFolder:SetAttribute("EndsAt", 0)
	newFolder.Parent = ReplicatedStorage
	folder = newFolder
	Remotes.get("MapReady").OnServerEvent:Connect(function(player: Player)
		if Round.loading() then hasMap[player] = true end
	end)

	Participants.onAdded(function(who)
		resetStats(who)
		Participants.characterAdded(who):Connect(function() who:SetAttribute("Streak", 0) end)
	end)

	while true do
		runRound()
	end
end

return RoundService
