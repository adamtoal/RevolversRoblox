--!strict
-- The round loop (Team Deathmatch): Lobby -> Countdown -> Playing -> Ended -> Lobby.
-- State lives in attributes on ReplicatedStorage.Round (see Shared/Round), so clients just read it.
--   Lobby: players are in the lobby without guns (SpawnService, MapService). Lasts until
--     Match.LobbyMinPlayers are on teams with at least one on each team.
--   Countdown: Match.Countdown seconds in the lobby with the map vote (MapService) open; then the winning
--     map loads, and everyone respawns at their team's spawns there with a revolver.
--   Playing: each elimination is one point for the killer's team (addKill, from ShotService).
--     Ends at once when a team reaches Match.ScoreCap.TeamDeathmatch (that team wins), or after
--     Match.RoundDuration seconds (more kills wins; equal scores are a draw).
--   Ended: firing and abilities are frozen (Shared/Round.frozen), the winner is shown for
--     Match.IntermissionDuration seconds, then everyone goes back to the lobby.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Match = require(Shared:WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local SpawnService = require(script.Parent:WaitForChild("SpawnService") :: ModuleScript)
local MapService = require(script.Parent:WaitForChild("MapService") :: ModuleScript)

local TEAM_NAMES = { "Cowboys", "Sheriffs" }

local RoundService = {}

local folder: Folder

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
	for _, player in Players:GetPlayers() do
		local team = player.Team
		if team and counts[team.Name] then
			counts[team.Name] += 1
		end
	end
	return counts
end

local function enoughPlayers(): boolean
	local counts = teamCounts()
	return counts.Cowboys + counts.Sheriffs >= Match.LobbyMinPlayers and counts.Cowboys > 0 and counts.Sheriffs > 0
end

local function score(team: string): number
	return folder:GetAttribute(`{team}Score`) or 0
end

-- The team with more kills, or "Draw".
local function leader(): string
	local cowboys, sheriffs = score("Cowboys"), score("Sheriffs")
	if cowboys > sheriffs then
		return "Cowboys"
	elseif sheriffs > cowboys then
		return "Sheriffs"
	end
	return "Draw"
end

-- A team at the cap, or nil.
local function capReached(): string?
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
local function respawnEveryone()
	local pending = 0
	for _, player in Players:GetPlayers() do
		-- Players still loading are spawned by SpawnService once they've loaded.
		if player.Team and player.Presence == Enum.PlayerPresence.Connected then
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

local function runRound()
	if folder:GetAttribute("State") ~= "Lobby" then
		setState("Lobby")
	end
	waitState(enoughPlayers)

	-- The map vote is only open during the countdown, so the vote sign shows only once a match can start.
	MapService.openVote()
	setState("Countdown", Match.Countdown)
	if waitState(function()
		return not enoughPlayers()
	end) then
		MapService.closeVote()
		return -- someone left: back to the lobby
	end

	for _, team in TEAM_NAMES do
		folder:SetAttribute(`{team}Score`, 0)
	end
	folder:SetAttribute("Winner", "")
	MapService.loadWinner()
	setState("Playing", Match.RoundDuration)
	respawnEveryone()
	waitState(function()
		return capReached() ~= nil or not enoughPlayers()
	end)

	local winner = capReached() or leader()
	folder:SetAttribute("Winner", winner)
	setState("Ended", Match.IntermissionDuration)
	-- Until Adam's UI shows it on screen, the result is only in the Output.
	print(`[RoundService] Result: {if winner == "Draw" then "Draw" else winner .. " win"} (Cowboys {score("Cowboys")} - Sheriffs {score("Sheriffs")})`)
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

-- Called by ShotService for every elimination: one point to the killer's team, only while Playing.
-- Reaching the cap ends the round on the next frame (runRound is watching capReached).
function RoundService.addKill(killer: Player)
	local team = killer.Team
	if not RoundService.isPlaying() or team == nil or not table.find(TEAM_NAMES, team.Name) then return end
	folder:SetAttribute(`{team.Name}Score`, score(team.Name) + 1)
end

function RoundService.start()
	local newFolder = Instance.new("Folder")
	newFolder.Name = Round.FOLDER_NAME
	for _, team in TEAM_NAMES do
		newFolder:SetAttribute(`{team}Score`, 0)
	end
	newFolder:SetAttribute("Winner", "")
	newFolder:SetAttribute("State", "Lobby")
	newFolder:SetAttribute("EndsAt", 0)
	newFolder.Parent = ReplicatedStorage
	folder = newFolder

	while true do
		runRound()
	end
end

return RoundService
