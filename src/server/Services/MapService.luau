--!strict
-- Maps, the map vote and where players spawn (docs/ASSETS.md).
--   Maps: Models in `ServerStorage.Maps`, each with `Geometry`, `Spawns`, `Bounds`.
--   The vote: during the countdown the server offers up to Match.MapVoteOptions maps at random, each with a mode (the one just
--     played can come up and win again). Players vote on the `MapVote` remote with an option (Round.option); one vote
--     each, changeable. Most votes wins when the countdown ends; a tie, or no votes, is a random pick
--     among the leaders. Bots vote too (Bots/Voter), but the players' votes come first: bots only settle a tie between them.
--   Loading: the winner is cloned to `Workspace.Map` for the match and removed back in the lobby.
--   Lobby: `Workspace.Lobby.Spawns` (the saloon). Spawns there may be any team.
-- Attributes on ReplicatedStorage.Round, for the UI:
--   MapOption1..N (string, Round.option) and MapVotes1..N (number), only while a vote is open
--   Map: name of the map being played, "" in the lobby
--   Mode: of the match being played, set when its map loads

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Match = require(Shared:WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Voter = require(script.Parent.Parent:WaitForChild("Bots"):WaitForChild("Voter") :: ModuleScript)

local MAP_NAME = "Map" -- the loaded map in Workspace
local MAX_NAME_LENGTH = 100 -- longer vote names are rejected without a lookup

local MapService = {}

local options: { string } = {}
local votes: { [Participants.Participant]: string } = {} -- plain table, cleared on leave (Roblox can drop weak Instance keys early)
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

-- Where bots stand in the saloon (docs/ASSETS.md): they also appear there.
function MapService.lobbySpots(): Instance?
	local lobby = Workspace:FindFirstChild("Lobby")
	return lobby and lobby:FindFirstChild("Nav")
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

-- Votes for each map: from players, and from everyone. One voter can be left out.
local function tally(except: Participants.Participant?): (Voter.Counts, Voter.Counts)
	local real: Voter.Counts, total: Voter.Counts = {}, {}
	for who, name in votes do
		if who == except or Participants.team(who) == nil then continue end
		total[name] = (total[name] or 0) + 1
		if not Participants.isBot(who) then real[name] = (real[name] or 0) + 1 end
	end
	return real, total
end

-- Writes the options and vote counts to ReplicatedStorage.Round.
local function publish()
	local folder = Round.folder()
	if folder == nil then return end
	local _, total = tally()
	for i = 1, Match.MapVoteOptions do
		local name = options[i]
		folder:SetAttribute(`MapOption{i}`, name)
		folder:SetAttribute(`MapVotes{i}`, if name then total[name] or 0 else nil)
	end
end

-- The cards for these maps: every map once before one comes back, and no mode twice before all had a turn. In the order of Match.Modes.
function MapService.offer(maps: { string }): { string }
	local first = random:NextInteger(0, #Match.Modes - 1)
	local byMode: { { string } } = {}
	for i = 1, #Match.Modes do byMode[i] = {} end
	for i = 0, math.min(Match.MapVoteOptions, #maps * #Match.Modes) - 1 do
		local shift = if #maps % #Match.Modes == 0 then i // #maps else 0 -- so a map's second card has another mode
		local mode = (first + i + shift) % #Match.Modes + 1
		table.insert(byMode[mode], Round.option(maps[i % #maps + 1], Match.Modes[mode]))
	end
	local list = {}
	for _, cards in byMode do table.move(cards, 1, #cards, #list + 1, list) end
	return list
end

-- Opens a new vote (RoundService: when the countdown starts).
function MapService.openVote()
	local names = available()
	for i = #names, 2, -1 do
		local j = random:NextInteger(1, i)
		names[i], names[j] = names[j], names[i]
	end
	options = MapService.offer(names)
	table.clear(votes)
	Voter.reset()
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
	print(`[MapService] {player.Name} voted {name}`)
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
	local real, total = tally()
	for _, name in options do
		local n = (real[name] or 0) * 1000 + (total[name] or 0) -- players first, then everyone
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
	local name, mode = Round.readOption(winner or "")
	local template = if winner and maps then maps:FindFirstChild(name) :: Model? else nil
	if winner == nil or template == nil then
		if folder then
			folder:SetAttribute("Map", "")
		end
		warn("[MapService] No map to load: add Models to ServerStorage.Maps (docs/ASSETS.md)")
		return
	end

	loadMap(template)
	if folder then
		folder:SetAttribute("Map", name)
		folder:SetAttribute("Mode", mode)
	end
	print(`[MapService] Map: {winner} ({real[winner] or 0} from players, {total[winner] or 0} in all)`)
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
	RunService.Heartbeat:Connect(function()
		if #options == 0 or Round.state() ~= "Countdown" then return end
		Voter.step(options, votes, tally, function(bot, name)
			votes[bot] = name
			publish()
		end)
	end)
	Participants.onRemoved(function(player)
		local hadVote = votes[player] ~= nil
		votes[player] = nil
		lastVoteAt[player] = nil
		if hadVote then
			publish()
		end
	end)
end

return MapService
