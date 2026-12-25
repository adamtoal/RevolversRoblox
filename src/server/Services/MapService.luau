--!strict
-- Maps, the map vote and where players spawn (docs/ASSETS.md).
--   Maps: Models in `ServerStorage.Maps`, each with `Geometry`, `Spawns`, `Bounds`.
--   The vote: during the countdown the server offers up to Match.MapVoteOptions maps at random (the map just
--     played can come up and win again). Players vote on the `MapVote` remote with a map name; one vote
--     each, changeable. Most votes wins when the countdown ends; a tie, or no votes, is a random pick
--     among the leaders.
--   Loading: the winner is cloned to `Workspace.Map` for the match and removed back in the lobby.
--   Lobby: `Workspace.Lobby.Spawns` (the saloon). Spawns there may be any team.
-- Attributes on ReplicatedStorage.Round, for the UI:
--   MapOption1..N (string, map name) and MapVotes1..N (number), only while a vote is open
--   Map: name of the map being played, "" in the lobby

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Match = require(Shared:WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

local MAP_NAME = "Map" -- the loaded map in Workspace
local MAX_NAME_LENGTH = 100 -- longer vote names are rejected without a lookup

local MapService = {}

local options: { string } = {}
local votes: { [Player]: string } = {} -- plain table, cleared on leave (Roblox can drop weak Instance keys early)
local lastVoteAt: { [Player]: number } = {}
local random = Random.new()

local function spawnsIn(container: Instance?): Instance?
	return container and container:FindFirstChild("Spawns")
end

function MapService.matchSpawns(): Instance?
	return spawnsIn(Workspace:FindFirstChild(MAP_NAME))
end

function MapService.lobbySpawns(): Instance?
	return spawnsIn(Workspace:FindFirstChild("Lobby"))
end

-- Names of the maps that can be played.
local function available(): { string }
	local names = {}
	local maps = ServerStorage:FindFirstChild("Maps")
	if maps then
		for _, map in maps:GetChildren() do
			if map:IsA("Model") and map:FindFirstChild("Spawns") then
				table.insert(names, map.Name)
			end
		end
	end
	return names
end

local function count(name: string): number
	local n = 0
	for player, choice in votes do
		if choice == name and player.Team then
			n += 1
		end
	end
	return n
end

-- Writes the options and vote counts to ReplicatedStorage.Round.
local function publish()
	local folder = Round.folder()
	if folder == nil then return end
	for i = 1, Match.MapVoteOptions do
		local name = options[i]
		folder:SetAttribute(`MapOption{i}`, name)
		folder:SetAttribute(`MapVotes{i}`, if name then count(name) else nil)
	end
end

-- Opens a new vote (RoundService: when the countdown starts).
function MapService.openVote()
	local names = available()
	for i = #names, 2, -1 do
		local j = random:NextInteger(1, i)
		names[i], names[j] = names[j], names[i]
	end
	options = table.move(names, 1, math.min(Match.MapVoteOptions, #names), 1, {})
	table.clear(votes)
	publish()
	if #options > 0 then
		print(`[MapService] Vote: {table.concat(options, ", ")}`)
	end
end

-- Closes the vote without loading anything (the countdown was cut short). The vote sign goes away.
function MapService.closeVote()
	options = {}
	table.clear(votes)
	publish()
end

local function onVote(player: Player, name: unknown)
	if type(name) ~= "string" or #name > MAX_NAME_LENGTH then return end
	if Round.state() ~= "Countdown" or player.Team == nil then return end -- no team: still loading
	if not table.find(options, name) then return end
	local now = os.clock()
	if now - (lastVoteAt[player] or -math.huge) < Match.MapVoteCooldown then return end
	lastVoteAt[player] = now

	votes[player] = name
	publish()
	print(`[MapService] {player.Name} voted {name} ({count(name)})`)
end

local function removeMap()
	local map = Workspace:FindFirstChild(MAP_NAME)
	if map then
		map:Destroy()
	end
end

local function loadMap(template: Model)
	removeMap()
	local map = template:Clone()
	map.Name = MAP_NAME
	map.Parent = Workspace
end

-- Closes the vote and loads the winner into Workspace.Map. Called when the countdown ends.
function MapService.loadWinner()
	local leaders: { string } = {}
	local best = -1
	for _, name in options do
		local n = count(name)
		if n > best then
			best, leaders = n, { name }
		elseif n == best then
			table.insert(leaders, name)
		end
	end
	local winner = if #leaders > 0 then leaders[random:NextInteger(1, #leaders)] else nil
	options = {}
	table.clear(votes)
	publish()

	local folder = Round.folder()
	local maps = ServerStorage:FindFirstChild("Maps")
	local template = if winner and maps then maps:FindFirstChild(winner) :: Model? else nil
	if winner == nil or template == nil then
		if folder then
			folder:SetAttribute("Map", "")
		end
		warn("[MapService] No map to load: add Models to ServerStorage.Maps (docs/ASSETS.md)")
		return
	end

	loadMap(template)
	if folder then
		folder:SetAttribute("Map", winner)
	end
	print(`[MapService] Map: {winner} ({best} {if best == 1 then "vote" else "votes"})`)
end

-- Back in the lobby: removes the map.
function MapService.unload()
	local folder = Round.folder()
	if folder then
		folder:SetAttribute("Map", "")
	end
	removeMap()
end

function MapService.start()
	Remotes.get("MapVote").OnServerEvent:Connect(onVote)
	Players.PlayerRemoving:Connect(function(player)
		local hadVote = votes[player] ~= nil
		votes[player] = nil
		lastVoteAt[player] = nil
		if hadVote then
			publish()
		end
	end)
end

return MapService
