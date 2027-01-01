--!strict
-- Who may stay in this server (user, 2026-12-31): nobody is ever put together with strangers, on any device. Everyone plays with bots in a
-- server of their own, and only friends come along.
--   Roblox does most of it: on the Creator Dashboard 7 of the 8 places are kept for friends, so its matchmaking gives everyone an empty
--   server at once, where whoever taps Join on a friend or accepts an invite gets in. Nobody loads twice.
--   Here the rest is checked: the first one in a server stays. After that only a friend of someone here, someone they invited, or one of
--   the same Roblox party does. Anyone else (the server list, Join on someone who isn't a friend, the setting changed) is sent on to a
--   reserved server of this same place, their own.
--   Roblox lets nobody join a reserved server, so those say where they are (announce): a friend of someone in one is sent there.
-- Nobody spawns and no data is loaded before this is settled (stays), so a move never leaves a claim on someone's saved data.
-- A stranger who can't be moved is asked to join again, never let in. Servers players bought themselves are left alone.
-- In Studio nobody is moved, unless ServerStorage has the attribute TestArrival.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Arrival") :: ModuleScript)

local ArrivalService = {}

local STUDIO = RunService:IsStudio()
local PUBLIC = game.PrivateServerId == "" and (not STUDIO or ServerStorage:GetAttribute("TestArrival") == true)
local RESERVED = not STUDIO and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0

local settled: { [Player]: boolean } = {} -- they belong here; cleared on leave
local failed: { [Player]: boolean } = {}

local function servers(): MemoryStoreHashMap
	return MemoryStoreService:GetHashMap(Config.StoreName)
end

-- Who invited them through Roblox, or nil. Roblox can take a few seconds to say so.
function ArrivalService.invitedBy(player: Player): number?
	local data = player:GetJoinData()
	local from = data.ReferredByPlayerId
	if type(from) == "number" and from ~= 0 then return from end
	local sent = data.TeleportData -- they came through another server
	local by = if type(sent) == "table" then (sent :: any).InvitedBy else nil
	return if type(by) == "number" then by else nil
end

-- Waits until it is clear where they belong. False: not here, they are on their way out.
function ArrivalService.stays(player: Player): boolean
	while not settled[player] and player.Parent do task.wait() end
	return settled[player] == true
end

-- Says where someone can be found by their friends.
local function announce(player: Player)
	local ok, problem = pcall(function() servers():SetAsync(tostring(player.UserId), game.PrivateServerId, Config.StoreFor) end)
	if not ok then warn(`[ArrivalService] Couldn't announce a server: {problem}`) end
end

local function settle(player: Player)
	if player.Parent == nil then return end
	settled[player] = true
	if RESERVED then task.spawn(announce, player) end
	player:SetAttribute("Arriving", nil)
end

-- The reserved server the player with this user ID is in now, or nil.
local function serverOf(userId: number): string?
	local ok, id = pcall(function() return servers():GetAsync(tostring(userId)) end)
	if not ok then warn(`[ArrivalService] Couldn't look up a server: {id}`) end
	return if ok and type(id) == "string" then id else nil
end

-- One try. True once they have left.
local function send(player: Player, server: string, from: number?): boolean
	failed[player] = nil
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = server
	options:SetTeleportData({ InvitedBy = from, Private = true })
	local ok, problem = pcall(function() TeleportService:TeleportAsync(game.PlaceId, { player }, options) end)
	if not ok then
		warn(`[ArrivalService] Moving {player.Name} failed: {problem}`)
		return player.Parent == nil
	end
	local started = os.clock()
	while player.Parent and not failed[player] and os.clock() - started < Config.LeaveWait do task.wait() end
	return player.Parent == nil
end

local function sendAway(player: Player)
	local own = HttpService:GenerateGUID(false)
	for _ = 1, Config.Tries do
		if player.Parent == nil or send(player, own) then return end
		task.wait(Config.RetryDelay)
	end
	if player.Parent then player:Kick("Couldn't start your game. Please join again.") end
end

local function isFriend(player: Player, userId: number): boolean
	for try = 1, Config.FriendTries do
		local ok, friend = pcall(function() return player:IsFriendsWithAsync(userId) end)
		if ok then return friend end
		if try < Config.FriendTries then task.wait(0.5) end
	end
	return false
end

-- They tapped Join on a friend who is in a reserved server: that server, or nil.
local function followed(player: Player): string?
	local id = player.FollowUserId
	if id == 0 or Players:GetPlayerByUserId(id) or not isFriend(player, id) then return nil end
	return serverOf(id)
end

local function invitedHere(player: Player): boolean
	local from = ArrivalService.invitedBy(player)
	return from ~= nil and Players:GetPlayerByUserId(from) ~= nil
end

-- Whether they came for someone who is here.
local function belongs(player: Player): boolean
	if invitedHere(player) then return true end
	for other in table.clone(settled) do
		if player.PartyId ~= "" and player.PartyId == other.PartyId or isFriend(player, other.UserId) then return true end
	end
	return false
end

local function onPlayer(player: Player)
	if not PUBLIC then
		settle(player)
		return
	end
	local joined = os.clock()
	player:SetAttribute("Arriving", true)
	local server = followed(player)
	if server and send(player, server) then return end -- else full, or just closed

	-- Nothing may yield between looking whether the server is empty and settling: two who arrive together would both stay.
	if next(settled) ~= nil and not belongs(player) then
		while not invitedHere(player) and player.Parent and os.clock() - joined < Config.InviteWait do task.wait(0.1) end
		if not invitedHere(player) then
			local from = ArrivalService.invitedBy(player)
			local theirs = if from then serverOf(from) else nil
			if theirs and send(player, theirs, from) then return end
			if next(settled) ~= nil then return sendAway(player) end -- whoever was here may have left meanwhile
		end
	end
	settle(player)

	-- Invited by someone in a reserved server; Roblox can say so a little later.
	while ArrivalService.invitedBy(player) == nil and player.Parent and os.clock() - joined < Config.LateInvite do task.wait(0.1) end
	local from = ArrivalService.invitedBy(player)
	if player.Parent == nil or from == nil or Players:GetPlayerByUserId(from) then return end
	local theirs = serverOf(from)
	if theirs then send(player, theirs, from) end
end

function ArrivalService.start()
	TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, problem: string)
		warn(`[ArrivalService] Moving {player.Name} failed: {result.Name} {problem}`)
		failed[player] = true
	end)
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		settled[player] = nil
		task.defer(function() failed[player] = nil end)
	end)
	for _, player in Players:GetPlayers() do task.spawn(onPlayer, player) end

	while RESERVED do
		task.wait(Config.StoreEvery)
		for player in table.clone(settled) do announce(player) end
	end
end

return ArrivalService
