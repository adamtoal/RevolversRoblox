--!strict
-- Maps, the map vote and where players spawn (docs/ASSETS.md).
--   Maps: Models in `ServerStorage.Maps`, each with `Geometry`, `Spawns`, `Bounds`.
--   The vote: in the lobby the server offers up to Match.MapVoteOptions maps at random (the map just
--     played can come up and win again). Players vote on the `MapVote` remote with a map name; one vote
--     each, changeable. Most votes wins when the countdown ends; a tie, or no votes, is a random pick
--     among the leaders.
--   Loading: the winner is cloned to `Workspace.Map` for the match and removed back in the lobby.
--   Lobby: `Workspace.Lobby.Spawns` (adamtoal builds it).
-- Attributes on ReplicatedStorage.Round, for the UI:
--   MapOption1..N (string, map name) and MapVotes1..N (number), only while a vote is open
--   Map: name of the map being played, "" in the lobby
-- Until the lobby exists, the lobby falls back to the map's spawns (players there have no gun; with no map in
-- Workspace one is loaded for it), and the
-- map then stays in Workspace between matches. Until maps are in ServerStorage.Maps, the map standing at
-- `Workspace.Outpost` is used without a vote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Match = require(Shared:WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

local MAP_NAME = "Map" -- the loaded map in Workspace
local FALLBACK_MAP = "Outpost" -- shortcut: the map standing in Workspace until maps move to ServerStorage.Maps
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
	return spawnsIn(Workspace:FindFirstChild(MAP_NAME)) or spawnsIn(Workspace:FindFirstChild(FALLBACK_MAP))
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
	for _, choice in votes do
		if choice == name then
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

function MapService.voteOpen(): boolean
	return #options > 0
end

-- Opens a new vote, unless one is already open (a countdown that was cut short keeps its votes).
function MapService.openVote()
	if MapService.voteOpen() then return end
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

local function onVote(player: Player, name: unknown)
	if type(name) ~= "string" or #name > MAX_NAME_LENGTH then return end
	local state = Round.state()
	if state ~= "Lobby" and state ~= "Countdown" then return end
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

function MapService.lobbySpawns(): Instance?
	local spawns = spawnsIn(Workspace:FindFirstChild("Lobby")) or MapService.matchSpawns()
	if spawns == nil then
		-- No lobby and no map in Workspace (the maps are in ServerStorage.Maps but the lobby isn't built
		-- yet): load one to stand in for the lobby.
		local maps = ServerStorage:FindFirstChild("Maps")
		local first = maps and maps:FindFirstChildWhichIsA("Model")
		if first and first:FindFirstChild("Spawns") then
			loadMap(first)
			spawns = MapService.matchSpawns()
		end
	end
	return spawns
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
		-- No maps in ServerStorage.Maps yet: play the one standing in Workspace.
		local fallback = Workspace:FindFirstChild(FALLBACK_MAP)
		if folder then
			folder:SetAttribute("Map", if fallback then FALLBACK_MAP else "")
		end
		if fallback == nil and Workspace:FindFirstChild(MAP_NAME) == nil then
			warn("[MapService] No maps: add Models to ServerStorage.Maps (docs/ASSETS.md)")
		end
		return
	end

	loadMap(template)
	if folder then
		folder:SetAttribute("Map", winner)
	end
	print(`[MapService] Map: {winner} ({best} {if best == 1 then "vote" else "votes"})`)
end

-- Back in the lobby: removes the map, unless the lobby is still using the map's spawns.
function MapService.unload()
	local folder = Round.folder()
	if folder then
		folder:SetAttribute("Map", "")
	end
	if spawnsIn(Workspace:FindFirstChild("Lobby")) then
		removeMap()
	end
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
