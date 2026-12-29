--!strict
-- Trades guns between two players in the saloon (adamtoal). The server keeps both offers; a client only says what it wants to change:
--   Ask(player), Answer(yes, busy?)   ask someone, answer the one who asked. Asking someone who has asked you is a yes.
--   Add(skin), Remove(skin)           one copy in or out of your offer. Any change takes both players off Ready.
--   Ready(version), Unready()         version = the offers the client was looking at: an older one is refused, so nobody
--   Confirm(version)                    ever agrees to something they haven't seen. Confirm works ConfirmWait after both are Ready.
--   Leave()                           calls it off, until both have confirmed.
-- To the client: Asked(player, seconds), AskOver(), Say(text), State(state), Over(text, done).
-- Who may trade: level Trading.MinLevel, "Allow trading" on, in the saloon, and in a country where Roblox allows trading paid
--   items (ShopService sets MayTrade). Only guns out of cases, which are also the only ones that can be had twice.
-- How the guns move without ever being lost or copied: Server/TradeGuns. Kills and charms are saved apart and stay.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Trading = require(Shared:WaitForChild("Config"):WaitForChild("Trading") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local TradeGuns = require(script.Parent.Parent:WaitForChild("TradeGuns") :: ModuleScript)
local CaseService = require(script.Parent:WaitForChild("CaseService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

type Side = { player: Player, guns: { string }, ready: boolean, confirmed: boolean }
type Trade = { sides: { Side }, version: number, stage: "Open" | "Check" | "Saving", confirmAt: number, changedAt: number }
type Request = { from: Player, at: number }

local TradeService = {}

local trades: { [Player]: Trade } = {} -- plain tables, cleared on leave
local requests: { [Player]: Request } = {} -- by the player who was asked
local askedAt: { [Player]: { [number]: number } } = {} -- by the one who asked: when, for each user ID
local lastChangeAt: { [Player]: number } = {}
local remote: RemoteEvent

local function send(player: Player, ...: any)
	if player.Parent then remote:FireClient(player, ...) end
end

local function inSaloon(player: Player): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("Armed") == false
end

-- Why this player can't trade now, told to themselves or to the other one. nil when they can.
local function problem(player: Player, own: boolean): string?
	local name = player.DisplayName
	local settings = player:FindFirstChild("Settings")
	if settings and settings:GetAttribute("Trading") == false then
		return if own then `Turn on "Allow trading" in Settings first` else "This user has disabled trading"
	end
	if player:GetAttribute("MayTrade") ~= true then
		return if own then "Trading isn't available in your country" else `{name} can't trade`
	end
	if ((player:GetAttribute("Level") or 0) :: number) < Trading.MinLevel then
		return if own then `You need level {Trading.MinLevel} to trade` else `{name} isn't level {Trading.MinLevel} yet`
	end
	if not inSaloon(player) then return if own then "You can only trade in the saloon" else `{name} is in a match` end
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving or profile.data.trades then
		return if own then "Your guns can't be traded right now" else `{name} can't trade right now`
	end
	return nil
end

local function sidesOf(trade: Trade, player: Player): (Side, Side)
	local a, b = trade.sides[1], trade.sides[2]
	if a.player == player then return a, b end
	return b, a
end

local function show(trade: Trade)
	for _, side in trade.sides do
		local own, other = sidesOf(trade, side.player)
		local profile = PlayerDataService.get(side.player)
		send(side.player, "State", {
			with = other.player,
			guns = own.guns,
			theirGuns = other.guns,
			ready = own.ready,
			theirReady = other.ready,
			confirmed = own.confirmed,
			theirConfirmed = other.confirmed,
			stage = trade.stage,
			version = trade.version,
			wait = math.max(trade.confirmAt - os.clock(), 0),
			stock = if profile then TradeGuns.all(profile.data) else {},
		})
	end
end

-- Ends a trade for both. text: what each of them reads, by side.
local function over(trade: Trade, done: boolean, textFor: (Side, Side) -> string)
	for _, side in trade.sides do
		if trades[side.player] == trade then trades[side.player] = nil end
	end
	for _, side in trade.sides do
		local own, other = sidesOf(trade, side.player)
		send(side.player, "Over", textFor(own, other), done)
	end
end

local function callOff(trade: Trade, who: Player)
	over(trade, false, function(own)
		return if own.player == who then "Trade called off" else `{who.DisplayName} called off the trade`
	end)
end

local function reopen(trade: Trade)
	trade.stage, trade.version, trade.changedAt = "Open", trade.version + 1, os.clock()
	for _, side in trade.sides do side.ready, side.confirmed = false, false end
	show(trade)
end

-- Both said yes. See Server/TradeGuns for why it goes in these steps. Yields.
local function commit(trade: Trade)
	local a, b = trade.sides[1], trade.sides[2]
	local profileA, profileB = PlayerDataService.get(a.player), PlayerDataService.get(b.player)
	if
		profileA == nil or profileB == nil or problem(a.player, true) or problem(b.player, true)
		or not TradeGuns.has(profileA.data, a.guns) or not TradeGuns.has(profileB.data, b.guns)
	then
		over(trade, false, function() return "The trade couldn't be made. Nothing has changed." end)
		return
	end
	trade.stage = "Saving"
	show(trade)

	local id = HttpService:GenerateGUID(false)
	local function saveBoth(): boolean
		local good, left = 0, 2
		for _, side in trade.sides do
			task.spawn(function()
				local ok, saved = pcall(PlayerDataService.saveNow, side.player)
				if ok and saved then good += 1 end
				left -= 1
			end)
		end
		while left > 0 do task.wait() end
		return good == 2
	end

	TradeGuns.mark(profileA.data, id)
	TradeGuns.mark(profileB.data, id)
	if not saveBoth() then
		-- Never decided, so it never happened. If a mark did get saved, the next load finds that out by itself.
		TradeGuns.unmark(profileA.data, id)
		TradeGuns.unmark(profileB.data, id)
		PlayerDataService.markDirty(a.player)
		PlayerDataService.markDirty(b.player)
		over(trade, false, function() return "The trade couldn't be saved. Nothing has changed." end)
		return
	end

	local ids = { a.player.UserId, b.player.UserId }
	local offer = { gives = { [tostring(ids[1])] = table.clone(a.guns), [tostring(ids[2])] = table.clone(b.guns) } }
	local record = PlayerDataService.decide(id, offer, ids)
	while record == nil do
		-- It may or may not have been written: keep asking. If both leave, their next load asks.
		if PlayerDataService.get(a.player) ~= profileA and PlayerDataService.get(b.player) ~= profileB then
			over(trade, false, function() return "" end)
			return
		end
		task.wait(Trading.SaveRetry)
		record = PlayerDataService.decide(id, offer, ids)
	end

	-- For someone who has left meanwhile this changes a copy nobody saves any more; their next load does it.
	TradeGuns.settle(profileA.data, id, record, ids[1])
	TradeGuns.settle(profileB.data, id, record, ids[2])
	for _, side in trade.sides do
		PlayerDataService.markDirty(side.player)
		CaseService.sendState(side.player)
	end
	if record.cancelled then
		over(trade, false, function() return "The trade couldn't be saved. Nothing has changed." end)
	else
		print(`[TradeService] {id}: {ids[1]} gave [{table.concat(a.guns, ", ")}], {ids[2]} gave [{table.concat(b.guns, ", ")}]`)
		over(trade, true, function(_, other) return `Trade with {other.player.DisplayName} done!` end)
	end
	if saveBoth() then PlayerDataService.forgetTrade(id) end
end

local function dropRequest(asked: Player)
	if requests[asked] == nil then return end
	requests[asked] = nil
	send(asked, "AskOver")
end

local function begin(a: Player, b: Player)
	dropRequest(a)
	dropRequest(b)
	askedAt[a], askedAt[b] = nil, nil -- the wait is only for after a no
	local why = problem(a, false) or problem(b, false)
	if why or trades[a] or trades[b] then
		for _, player in { a, b } do send(player, "Say", why or "That trade can't start any more") end
		return
	end
	local function side(player: Player): Side return { player = player, guns = {}, ready = false, confirmed = false } end
	local trade: Trade = { sides = { side(a), side(b) }, version = 1, stage = "Open", confirmAt = 0, changedAt = os.clock() }
	trades[a], trades[b] = trade, trade
	show(trade)
end

local function onAsk(player: Player, target: unknown)
	if typeof(target) ~= "Instance" or not target:IsA("Player") or target == player or target.Parent ~= Players then return end
	if trades[player] then return end
	local waiting = requests[player]
	if waiting and waiting.from == target then
		begin(target, player)
		return
	end
	local why = problem(player, true) or problem(target, false)
	local mine, now = askedAt[player] or {}, os.clock()
	if why == nil then
		if trades[target] or requests[target] then
			why = `{target.DisplayName} is busy right now`
		elseif now - (mine[target.UserId] or -math.huge) < Trading.AskAgain then
			why = `You just asked {target.DisplayName}`
		end
	end
	if why then
		send(player, "Say", why)
		return
	end
	-- One question at a time: a new one takes the last one back.
	for asked, request in requests do
		if request.from == player then dropRequest(asked) end
	end
	mine[target.UserId], askedAt[player] = now, mine
	local request: Request = { from = player, at = now }
	requests[target] = request
	send(target, "Asked", player, Trading.AskTime)
	send(player, "Say", `Asked {target.DisplayName} to trade`)
	task.delay(Trading.AskTime, function()
		if requests[target] ~= request then return end
		dropRequest(target)
		send(player, "Say", `{target.DisplayName} didn't answer`)
	end)
end

local function onAnswer(player: Player, yes: unknown, busy: unknown)
	local request = requests[player]
	if request == nil then return end
	if yes == true then
		begin(request.from, player)
		return
	end
	dropRequest(player)
	if busy == true then -- in another menu, so they never saw it: may be asked again right away
		local mine = askedAt[request.from]
		if mine then mine[player.UserId] = nil end
		send(request.from, "Say", `{player.DisplayName} is busy right now`)
	else
		send(request.from, "Say", `{player.DisplayName} doesn't want to trade now`)
	end
end

-- Changes to a trade that is going on.
local actions: { [string]: (Trade, Side, Side, unknown) -> () } = {
	Add = function(trade, own, _, skin)
		local profile = PlayerDataService.get(own.player)
		if type(skin) ~= "string" or #skin > 50 or profile == nil or #own.guns >= Trading.Guns then return end
		local guns = table.clone(own.guns)
		table.insert(guns, skin)
		if not TradeGuns.has(profile.data, guns) then return end
		own.guns = guns
		reopen(trade)
	end,
	Remove = function(trade, own, _, skin)
		local at = if type(skin) == "string" then table.find(own.guns, skin) else nil
		if at == nil then return end
		table.remove(own.guns, at)
		reopen(trade)
	end,
	Ready = function(trade, own, other, version)
		if trade.stage ~= "Open" or version ~= trade.version or own.ready or #own.guns + #other.guns == 0 then return end
		own.ready, trade.changedAt = true, os.clock()
		if other.ready then trade.stage, trade.confirmAt = "Check", os.clock() + Trading.ConfirmWait end
		show(trade)
	end,
	Unready = function(trade, own)
		if own.ready then reopen(trade) end
	end,
	Confirm = function(trade, own, other, version)
		if trade.stage ~= "Check" or version ~= trade.version or os.clock() < trade.confirmAt or own.confirmed then return end
		own.confirmed, trade.changedAt = true, os.clock()
		if other.confirmed then commit(trade) else show(trade) end
	end,
}

local function onRemote(player: Player, action: unknown, value: unknown, more: unknown)
	if action == "Answer" then return onAnswer(player, value, more) end
	local trade = trades[player]
	if action == "Leave" then
		if trade and trade.stage ~= "Saving" then callOff(trade, player) end
		return
	end
	local now = os.clock()
	if now - (lastChangeAt[player] or -math.huge) < Trading.RequestGap then return end
	lastChangeAt[player] = now
	if action == "Ask" then return onAsk(player, value) end
	local change = if type(action) == "string" then actions[action] else nil
	if change == nil or trade == nil or trade.stage == "Saving" then return end
	local own, other = sidesOf(trade, player)
	change(trade, own, other, value)
end

function TradeService.start()
	remote = Remotes.get("Trade")
	remote.OnServerEvent:Connect(onRemote)
	Players.PlayerRemoving:Connect(function(player)
		local trade = trades[player]
		if trade and trade.stage ~= "Saving" then -- one that is being saved goes on without them
			over(trade, false, function() return `{player.DisplayName} left. Nothing has changed.` end)
		end
		requests[player], askedAt[player], lastChangeAt[player] = nil, nil, nil
		for asked, request in requests do
			if request.from == player then dropRequest(asked) end
		end
	end)
	-- Trades nobody touches, and ones where somebody is no longer in the saloon.
	while true do
		task.wait(1)
		local seen: { [Trade]: boolean } = {}
		for _, trade in table.clone(trades) do
			if seen[trade] or trade.stage == "Saving" then continue end
			seen[trade] = true
			if os.clock() - trade.changedAt > Trading.IdleTime then
				over(trade, false, function() return "The trade took too long" end)
			elseif not inSaloon(trade.sides[1].player) or not inSaloon(trade.sides[2].player) then
				over(trade, false, function() return "The match has started. The trade is off." end)
			end
		end
	end
end

return TradeService
