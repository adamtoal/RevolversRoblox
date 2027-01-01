--!strict
-- The best players of the whole game, by kills and by wins, for the stage in the saloon (Config/Leaderboards; drawn by LeaderboardController).
--   Scores: one OrderedDataStore per list, key "User_<UserId>", from what is already saved (data.guns and data.progress). Studio has its own.
--   Bots and the game's owner are never in them. Nobody is until they play once after 2026-12-31, when this was made.
--   The lists: one server reads the stores, adds names and what each of them has equipped, and shares it in a MemoryStore; the others only
--   take that. Everyone plays in a server of their own, so without this every player would cost a dozen reads every two minutes.
--   Clients read them as JSON in the StringValue ReplicatedStorage.Leaderboards:
--     { at, lists = { [Id] = { rows = { { id, name, score, outfit, gun } }, ids = { user ID, best first } } } }

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Leaderboards") :: ModuleScript)
local Data = require(Shared:WaitForChild("Config"):WaitForChild("Data") :: ModuleScript)
local isAdmin = require(Shared:WaitForChild("Admin") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

local LeaderboardService = {}

local saved: { [Player]: { [string]: number } } = {} -- what is in the stores already. Plain table, cleared on leave
local made: any = nil -- the lists everyone sees now
local value: StringValue

local function store(board: any): OrderedDataStore
	return DataStoreService:GetOrderedDataStore(board.Store .. (if RunService:IsStudio() then "Studio" else ""))
end

-- What someone has, out of their saved data.
function LeaderboardService.scores(data: any): { [string]: number }
	local kills = 0
	for _, gun in if type(data.guns) == "table" then data.guns else {} do
		if type(gun) == "table" and type(gun.kills) == "number" then kills += gun.kills end
	end
	local wins = type(data.progress) == "table" and data.progress.wins
	return { Kills = kills, Wins = if type(wins) == "number" then wins else 0 }
end

local function save(player: Player)
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving or isAdmin(player) then return end
	local before = saved[player] or {}
	saved[player] = before
	local scores = LeaderboardService.scores(profile.data)
	for _, board in Config.Boards do
		local score = scores[board.Id]
		if score <= 0 or before[board.Id] == score then continue end
		local ok, problem = pcall(function() store(board):SetAsync(Data.KeyPrefix .. player.UserId, score) end)
		if ok then before[board.Id] = score else warn(`[Leaderboards] Saving {board.Id} failed: {problem}`) end -- the next time tries again
	end
end

-- Reads the stores. nil when Roblox doesn't answer: then the old lists stay.
local function make(): any?
	local lists: { [string]: any }, looks: { [number]: any } = {}, {}
	local ok, problem = pcall(function()
		for _, board in Config.Boards do
			local rows, ids = {}, {}
			for _, entry in store(board):GetSortedAsync(false, Config.Ranked):GetCurrentPage() do
				local id = tonumber(string.match(entry.key, "%d+$"))
				if id == nil then continue end
				table.insert(ids, id)
				if #rows < Config.Rows then
					table.insert(rows, { id = id, score = entry.value })
					looks[id] = { name = "Someone" }
				end
			end
			lists[board.Id] = { rows = rows, ids = ids }
		end
		local all: { number } = {}
		for id in looks do table.insert(all, id) end
		if #all > 0 then
			for _, info in UserService:GetUserInfosByUserIdsAsync(all) do looks[info.Id].name = info.DisplayName end
		end
	end)
	if not ok then
		warn(`[Leaderboards] Couldn't read the lists: {problem}`)
		return nil
	end
	for id, look in looks do
		local _, data = PlayerDataService.peek(id)
		local equipped = data and data.equipped
		if type(equipped) == "table" then look.outfit, look.gun = equipped.Characters, equipped.Revolvers end
	end
	for _, list in lists do
		for _, row in list.rows do
			local look = looks[row.id]
			row.name, row.outfit, row.gun = look.name, look.outfit, look.gun
		end
	end
	return { at = os.time(), lists = lists }
end

-- ponytail: servers that notice at the same moment all make one; claim it first (UpdateAsync) if reads ever run short.
local function refresh()
	local map = MemoryStoreService:GetHashMap(Config.Shared)
	local _, shared = pcall(function() return map:GetAsync("Lists") end)
	local newest = if type(shared) == "table" and type(shared.at) == "number" and (made == nil or shared.at > made.at) then shared else made
	if newest == nil or os.time() - newest.at >= Config.Refresh then
		local new = make()
		if new then
			newest = new
			local ok, problem = pcall(function() map:SetAsync("Lists", new, Config.KeepFor) end)
			if not ok then warn(`[Leaderboards] Couldn't share the lists: {problem}`) end
		end
	end
	if newest and newest ~= made then
		made = newest
		value.Value = HttpService:JSONEncode(newest)
	end
end

function LeaderboardService.start()
	value = Instance.new("StringValue")
	value.Name = "Leaderboards"
	value.Parent = ReplicatedStorage

	PlayerDataService.onLoaded(function(player) save(player) end)
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		saved[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.SaveEvery)
			for _, player in Players:GetPlayers() do save(player) end
		end
	end)
	while true do
		refresh()
		task.wait(Config.Check)
	end
end

return LeaderboardService
