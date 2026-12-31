--!strict
-- Who may stay in this server (user, 2026-12-31): someone on a phone or tablet never plays with strangers. They go to a private
-- server of their own (a reserved server of this same place), where bots fill the match. Only friends come along:
--   whoever accepts a Roblox invite from a phone player, or taps Join on one who is their friend, is sent on to that player's
--   server, on any device. Tapping Join on one who isn't a friend does nothing;
--   a phone player who was invited by, or joined, a friend who is in this server stays with them, strangers or not (user).
-- Nobody spawns and no data is loaded before this is settled (stays), so a move never leaves a claim on someone's saved data.
-- A phone player who can't be moved is asked to join again, never let in. Servers players bought themselves are left alone.
-- In Studio nobody is moved, unless ServerStorage has the attribute TestPhones.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Arrival") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

local ArrivalService = {}

local STUDIO = RunService:IsStudio()
local PUBLIC = game.PrivateServerId == "" and (not STUDIO or ServerStorage:GetAttribute("TestPhones") == true)
local RESERVED = not STUDIO and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0

local phone: { [Player]: boolean } = {} -- what their device said; cleared on leave, like all of these
local settled: { [Player]: boolean } = {}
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

local function settle(player: Player)
	if player.Parent == nil then return end
	settled[player] = true
	player:SetAttribute("Arriving", nil)
end

-- The private server the phone player with this user ID is in now, or nil.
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

local function movePhone(player: Player, friends: string?, from: number?)
	if friends and send(player, friends, from) then return end -- full, or just closed: then their own
	local own = HttpService:GenerateGUID(false)
	for _ = 1, Config.Tries do
		if player.Parent == nil or send(player, own) then return end
		task.wait(Config.RetryDelay)
	end
	if player.Parent then player:Kick("Couldn't start your game. Please join again.") end
end

local function isHere(userId: number?): boolean
	return userId ~= nil and userId ~= 0 and Players:GetPlayerByUserId(userId) ~= nil
end

-- They tapped Join on a friend who plays in a private server: that server, or nil.
local function followed(player: Player): string?
	local id = player.FollowUserId
	if id == 0 or isHere(id) then return nil end
	local ok, friend = pcall(function() return player:IsFriendsWithAsync(id) end)
	return if ok and friend then serverOf(id) else nil
end

local function onPlayer(player: Player)
	local joined = os.clock()
	local sent = player:GetJoinData().TeleportData
	if not PUBLIC or STUDIO and type(sent) == "table" and (sent :: any).Private then -- in Studio a reserved server looks like any other
		settle(player)
		return
	end
	player:SetAttribute("Arriving", true)
	while phone[player] == nil and player.Parent do task.wait() end
	local joining = followed(player)
	if not phone[player] and joining == nil and ArrivalService.invitedBy(player) == nil then settle(player) end

	local wait = if phone[player] or joining then Config.InviteWait else Config.LateInvite
	local from = ArrivalService.invitedBy(player)
	while from == nil and player.Parent and os.clock() - joined < wait and not (phone[player] and isHere(player.FollowUserId)) do
		task.wait(0.1)
		from = ArrivalService.invitedBy(player)
	end
	if player.Parent == nil then return end

	local withFriend = isHere(from) or phone[player] and isHere(player.FollowUserId)
	local friends = if withFriend then nil else (if from then serverOf(from) else nil) or joining
	if phone[player] and not withFriend then
		movePhone(player, friends, from)
		return
	end
	if friends and send(player, friends, from) then return end
	settle(player)
end

-- Says where a phone player can be found by the friends they invite.
local function announce(player: Player)
	local ok, problem = pcall(function() servers():SetAsync(tostring(player.UserId), game.PrivateServerId, Config.StoreFor) end)
	if not ok then warn(`[ArrivalService] Couldn't announce a server: {problem}`) end
end

function ArrivalService.start()
	Remotes.get("Arrived").OnServerEvent:Connect(function(player: Player, touch: unknown)
		if phone[player] ~= nil or player.Parent == nil then return end
		phone[player] = touch == true
		if RESERVED and phone[player] then announce(player) end
	end)
	TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, problem: string)
		warn(`[ArrivalService] Moving {player.Name} failed: {result.Name} {problem}`)
		failed[player] = true
	end)
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		phone[player], settled[player] = nil, nil
		task.defer(function() failed[player] = nil end)
	end)
	for _, player in Players:GetPlayers() do task.spawn(onPlayer, player) end

	while RESERVED do
		task.wait(Config.StoreEvery)
		for player in table.clone(phone) do
			if phone[player] then announce(player) end
		end
	end
end

return ArrivalService
