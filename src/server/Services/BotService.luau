--!strict
-- Makes and removes bots. A bot is a record in ReplicatedStorage.Bots (Shared/Participants); teams, spawning, guns, shots
-- and scores are done by the same services as for players. Bots/Brain fights, Bots/Walker walks.
-- Fills every casual match up to Match.MaxPlayers by itself (Config/Bots.Fill): bots arrive while anyone is here, one goes
-- when a player needs its place, and one comes when a player leaves. Someone who joined during a match only waits in the
-- saloon, so a bot keeps that place until they press Play. Nothing is handed over: scores belong to the team, stats start at 0.
-- The owner can limit the number in the admin menu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Bots = require(Config:WaitForChild("Bots") :: ModuleScript)
local BotPeople = require(Config:WaitForChild("BotPeople") :: ModuleScript)
local Match = require(Config:WaitForChild("Match") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Standings = require(Shared:WaitForChild("Standings") :: ModuleScript)
local isAdmin = require(Shared:WaitForChild("Admin") :: ModuleScript)
local SpawnService = require(script.Parent:WaitForChild("SpawnService") :: ModuleScript)
local Debug = require(script.Parent.Parent:WaitForChild("Bots"):WaitForChild("Debug") :: ModuleScript)
local Chat = require(script.Parent.Parent.Bots:WaitForChild("Chat") :: ModuleScript)
local Difficulty = require(script.Parent.Parent.Bots:WaitForChild("Difficulty") :: ModuleScript)
local Identity = require(script.Parent.Parent.Bots:WaitForChild("Identity") :: ModuleScript)
local Brain = require(script.Parent.Parent.Bots:WaitForChild("Brain") :: ModuleScript)

local BotService = {}

local brains: { [Participants.Participant]: Brain.Brain } = {} -- cleared when a bot goes
local cost = 0 -- seconds one frame of all bots takes, smoothed
local limit = if Bots.Fill then Match.MaxPlayers else 0
local nextAt: number? = nil -- when the next bot comes
local random = Random.new()
local made = 0 -- never reused, so an old shot can't be mistaken for a new bot's
local lastSetAt: { [Player]: number } = {} -- cleared on leave

function BotService.add(): Participants.Participant
	made += 1
	local bot = Instance.new("Folder")
	bot.Name = `Bot{made}`
	Identity.give(bot)
	local character = Instance.new("ObjectValue")
	character.Name = "Character"
	character.Parent = bot
	bot.Parent = Participants.folder
	SpawnService.enter(bot)
	brains[bot] = Brain.new(bot)
	Chat.watch(bot)
	return bot
end

function BotService.remove(bot: Participants.Participant)
	brains[bot] = nil
	local character = Participants.character(bot)
	bot:Destroy()
	if character then character:Destroy() end
end

-- How many bots there should be now; nil = leave it as it is.
local function wanted(): number?
	local state, players = Round.state(), Players:GetPlayers()
	if #players == 0 then return 0 end
	if state == "Ended" then return nil end
	local real = 0
	for _, player in players do
		if player:GetAttribute("Arriving") then continue end -- may be about to leave for a private server
		if state ~= "Playing" or player.Team then real += 1 end
	end
	return math.min(math.max(Match.MaxPlayers - real, 0), limit)
end

-- The bot nobody misses: from the bigger team (in Free-for-All: with the fewest kills), the farthest from every real player.
local function leastSeen(): Participants.Participant?
	local sizes: { [string]: number } = {}
	for _, who in Participants.all() do
		local team = Participants.team(who) or ""
		sizes[team] = (sizes[team] or 0) + 1
	end
	local best, bestScore = nil, -math.huge
	for _, bot in Participants.bots() do
		local character = Participants.character(bot)
		local nearest = 1000
		for _, player in Players:GetPlayers() do
			if character and player.Character then nearest = math.min(nearest, (character:GetPivot().Position - player.Character:GetPivot().Position).Magnitude) end
		end
		local first = if Round.mode() == "FreeForAll" then -Standings.kills(bot) else sizes[Participants.team(bot) or ""]
		local score = first * 10000 + nearest
		if score > bestScore then best, bestScore = bot, score end
	end
	return best
end

-- Every frame: too many go at once, missing ones come one by one.
local function fill()
	local want, have = wanted(), #Participants.bots()
	if want == nil then return end
	while have > want do
		BotService.remove(leastSeen() :: Participants.Participant)
		have -= 1
	end
	if have == want then
		nextAt = nil
		return
	end
	if nextAt == nil then
		local range = if Round.state() == "Playing" then Bots.ReplaceAfter else Bots.ArriveEvery
		nextAt = os.clock() + random:NextNumber(range[1], range[2])
	elseif os.clock() >= nextAt then
		nextAt = nil
		BotService.add()
	end
end

-- At most this many bots (admin menu).
function BotService.setCount(count: number)
	limit = math.clamp(count, 0, Match.MaxPlayers)
	print(`[BotService] at most {limit} bots`)
end

local function onSetBots(player: Player, count: unknown)
	if not isAdmin(player) then return end
	if count == "ShowPaths" or count == "HidePaths" then
		Debug.show(if count == "ShowPaths" then player else nil)
		return
	end
	if count == "Fill" then count = Match.MaxPlayers end
	if type(count) ~= "number" or count ~= count or count % 1 ~= 0 then return end
	local now = os.clock()
	if now - (lastSetAt[player] or -math.huge) < Bots.SetCooldown then return end
	lastSetAt[player] = now
	BotService.setCount(count)
end

local function step(dt: number)
	fill()
	local started = os.clock()
	for _, brain in brains do brain:step(dt) end
	cost += (os.clock() - started - cost) * 0.05
	Debug.step(brains, cost)
end

local function onState()
	local state = Round.state()
	if state == "Playing" then
		for _, brain in brains do brain:adapt() end
	elseif state == "Ended" then
		local results = {}
		for _, player in Players:GetPlayers() do
			table.insert(results, { kills = player:GetAttribute("RoundKills") or 0, deaths = player:GetAttribute("RoundDeaths") or 0 })
		end
		Difficulty.value = Difficulty.after(Difficulty.value, results)
	elseif state == "Lobby" then
		for _, bot in Participants.bots() do -- like players, some leave after a match
			if random:NextNumber() < BotPeople.LeaveChance then BotService.remove(bot) end
		end
	end
	local folder = Round.folder()
	Chat.onState(state, folder and folder:GetAttribute("Winner") :: string?)
end

function BotService.start()
	Chat.start()
	task.spawn(function()
		ReplicatedStorage:WaitForChild(Round.FOLDER_NAME):GetAttributeChangedSignal("State"):Connect(onState)
	end)
	RunService.Heartbeat:Connect(step)
	Remotes.get("SetBots").OnServerEvent:Connect(onSetBots)
	Players.PlayerRemoving:Connect(function(player)
		lastSetAt[player] = nil
		if Debug.viewer == player then Debug.show(nil) end
	end)
end

return BotService
