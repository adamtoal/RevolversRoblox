--!strict
-- Buys something from the shop for someone else. From the client, over the remote Gift:
--   Check(id, userId)                may this be given to them?
--   Send(id, userId, note, hidden)   opens Roblox's purchase window for it. note: a number of Gifts.Notes
--   Opened(presentId)                they have opened the first present
-- To the client: Checked(id, userId, problem?), No(id, problem), Cancelled(id), Sent(id, name, here), Present(present?).
-- What is bought is the same developer product as for yourself. So who it is for is saved in the buyer's own data (data.gifting, by item)
--   BEFORE the window opens, and the receipt (ShopService.receive) looks there. It is forgotten when the window closes unpaid, when they buy the
--   same for themselves, or LeftOver seconds after they come back: until then Roblox repeats receipts the last server didn't finish.
-- A paid gift goes into the other player's gift record (PlayerDataService.putGift) before the receipt counts as done, so it reaches them
--   wherever they are, once. collect() moves it into their own data: at once if they are here, otherwise when they join.
-- An outfit or a death is theirs from then on; Stars when they have opened it (data.presents is what they still have to open).
-- Someone who got it twice after all gets Stars instead (Gifts.StarsPerRobux).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gifts = require(Shared:WaitForChild("Config"):WaitForChild("Gifts") :: ModuleScript) :: any
local Products = require(Shared:WaitForChild("Products") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local ProgressService = require(script.Parent:WaitForChild("ProgressService") :: ModuleScript)

export type Gifting = { to: number, name: string, note: number, hidden: boolean, at: number, paid: boolean? }

local GiftService = {}

local lastAt: { [Player]: number } = {} -- plain tables, cleared on leave
local sending: { [Player]: boolean } = {}
local collecting: { [Player]: "Busy" | "Again" } = {}
local known: { [number]: { at: number, name: string?, owned: any, coming: { any }? } } = {} -- what was looked up about someone

local function tell(player: Player, ...: any)
	if player.Parent then Remotes.get("Gift"):FireClient(player, ...) end
end

local function giftable(id: unknown): any
	local item = if type(id) == "string" then Products.items[id] else nil
	return if item and (item.kind == "Outfit" or item.kind == "Death" or item.kind == "Stars") and item.robux and item.product ~= 0 then item else nil
end

local function lookUp(userId: number): any
	for id, entry in known do if os.clock() - entry.at > Gifts.Remember then known[id] = nil end end
	local entry = known[userId] or { at = os.clock() }
	known[userId] = entry
	return entry
end

-- Why this can't be given to them, or nil and their name. Yields.
local function check(player: Player, item: any, userId: number): (string?, string?)
	if userId == player.UserId then return "Yourself" end
	if item.kind == "Stars" and not player:GetAttribute("PaidRandom") then return "Restricted" end
	local who = Players:GetPlayerByUserId(userId)
	if who then
		if item.tab and LoadoutService.owns(who, item.tab, item.id) then return "Has" end
		if item.kind == "Stars" and not who:GetAttribute("PaidRandom") then return "TheirCountry" end
		return nil, who.DisplayName
	end
	local entry = lookUp(userId)
	if entry.name == nil then
		local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, { userId })
		if not ok then return "Failed" end
		if infos[1] == nil then return "Nobody" end
		entry.name = infos[1].DisplayName
	end
	if item.tab then
		if entry.coming == nil then
			local ok, data = PlayerDataService.peek(userId)
			local coming = if ok then PlayerDataService.gifts(userId) else nil
			if coming == nil then return "Failed" end
			entry.owned, entry.coming = type(data) == "table" and data.owned or {}, coming
		end
		if type(entry.owned[item.tab]) == "table" and entry.owned[item.tab][item.id] then return "Has" end
		for _, gift in entry.coming :: { any } do if gift.item == item.id then return "Has" end end
	end
	return nil, entry.name
end

---------------------------------------------------------------- the buyer

-- Who the next receipt for this item is for, or nil: the buyer.
function GiftService.waiting(data: any, id: string): Gifting?
	return type(data.gifting) == "table" and data.gifting[id] or nil
end

-- The next one of these is not a gift. False while one that was paid for still waits for its receipt. Yields if there was one.
function GiftService.forget(player: Player, id: string): boolean
	local profile = PlayerDataService.get(player)
	local gift = profile and GiftService.waiting(profile.data, id)
	if profile == nil or gift == nil then return true end
	if gift.paid and os.time() - gift.at < Gifts.PaidWait then return false end
	profile.data.gifting[id] = nil
	return PlayerDataService.saveNow(player)
end

-- Puts a paid gift where the other player will find it. True once it is safely there; calling it again changes nothing. Yields.
function GiftService.deliver(player: Player, gift: Gifting, item: any, purchaseId: string): boolean
	local there = PlayerDataService.putGift(gift.to, {
		id = purchaseId, item = item.id, note = gift.note, at = os.time(),
		from = player.UserId, name = player.DisplayName, hidden = gift.hidden or nil,
	})
	known[gift.to] = nil
	if there then
		local who = Players:GetPlayerByUserId(gift.to)
		if who then task.spawn(GiftService.collect, who) end
	end
	return there
end

-- The receipt has been written down: the buyer may see it go. Never yields.
function GiftService.sent(player: Player, data: any, id: string)
	local gift = GiftService.waiting(data, id)
	if gift == nil then return end
	data.gifting[id] = nil
	tell(player, "Sent", id, gift.name, Players:GetPlayerByUserId(gift.to) ~= nil)
end

-- Roblox's window for this item was closed.
function GiftService.closed(player: Player, id: string, bought: boolean)
	local profile = PlayerDataService.get(player)
	local gift = profile and GiftService.waiting(profile.data, id)
	if profile == nil or gift == nil then return end
	if bought then
		gift.paid, gift.at = true, os.time()
	elseif not gift.paid then
		profile.data.gifting[id] = nil
		tell(player, "Cancelled", id)
	end
	PlayerDataService.markDirty(player)
end

local function send(player: Player, item: any, userId: number, note: number, hidden: boolean): string?
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving then return "NotLoaded" end
	local problem, name = check(player, item, userId)
	if problem then return problem end
	-- A second window can't open over the first: it would count as closed unpaid, and the first one's receipt would find nobody to give it to.
	if player:GetAttribute("RobuxWindow") then return "Failed" end
	if not GiftService.forget(player, item.id) then return "Waiting" end
	local data = profile.data
	if type(data.gifting) ~= "table" then data.gifting = {} end
	data.gifting[item.id] = { to = userId, name = name, note = note, hidden = hidden, at = os.time() }
	if not PlayerDataService.saveNow(player) then
		data.gifting[item.id] = nil
		return "Failed"
	end
	if player.Parent == nil then return nil end
	player:SetAttribute("RobuxWindow", true)
	MarketplaceService:PromptProductPurchase(player, item.product)
	return nil
end

---------------------------------------------------------------- the one who gets it

local function publish(player: Player)
	local profile = PlayerDataService.get(player)
	local present = profile and profile.data.presents and profile.data.presents[1]
	if present then tell(player, "Present", present) end
end

-- Moves what was given to them into their own data. Yields.
function GiftService.collect(player: Player)
	if collecting[player] then
		collecting[player] = "Again"
		return
	end
	repeat
		collecting[player] = "Busy"
		local profile = PlayerDataService.get(player)
		if profile == nil or not profile.saving then break end
		local data, done = profile.data, {}
		for _, gift in PlayerDataService.gifts(player.UserId) or {} do
			local item = Products.items[gift.item]
			if item == nil then
				warn(`[GiftService] "{gift.item}" was given but isn't in the config: it waits until it is`)
				continue
			end
			table.insert(done, gift.id)
			if type(data.receipts) ~= "table" then data.receipts = {} end
			if table.find(data.receipts, gift.id) then continue end -- saved, but not taken out of the record any more
			table.insert(data.receipts, gift.id)
			while #data.receipts > Gifts.History do table.remove(data.receipts, 1) end
			local stars: number? = if item.kind == "Stars" then item.count else nil
			if item.tab then
				if LoadoutService.owns(player, item.tab, item.id) then
					stars = item.robux * Gifts.StarsPerRobux
				else
					LoadoutService.unlock(player, item.tab, item.id)
				end
			end
			if type(data.presents) ~= "table" then data.presents = {} end
			-- Who hides their name is never sent to the other player, and not saved with them either.
			table.insert(data.presents, { id = gift.id, item = item.id, note = gift.note, stars = stars, from = not gift.hidden and gift.from or nil, name = not gift.hidden and gift.name or nil })
		end
		if #done > 0 and PlayerDataService.saveNow(player) then PlayerDataService.forgetGifts(player.UserId, done, Gifts.History) end
	until collecting[player] ~= "Again"
	collecting[player] = nil
	publish(player)
end

local function opened(player: Player, presentId: unknown)
	local profile = PlayerDataService.get(player)
	local presents = profile and profile.data.presents
	if profile == nil or type(presents) ~= "table" or presents[1] == nil or presents[1].id ~= presentId then return end
	local present = table.remove(presents, 1)
	if present.stars then ProgressService.addBought(player, profile.data, present.stars) end
	PlayerDataService.markDirty(player)
	publish(player)
end

----------------------------------------------------------------

local function onGift(player: Player, action: unknown, id: unknown, userId: unknown, note: unknown, hidden: unknown)
	if action == "Opened" then return opened(player, id) end
	local item = giftable(id)
	if item == nil or type(userId) ~= "number" or userId < 1 or userId > 2 ^ 53 or userId % 1 ~= 0 then return end -- also not NaN
	local now = os.clock()
	if sending[player] or now - (lastAt[player] or -math.huge) < Gifts.Cooldown then return tell(player, if action == "Check" then "Checked" else "No", item.id, if action == "Check" then userId else "Failed", "Failed") end
	lastAt[player] = now
	if action == "Check" then
		tell(player, "Checked", item.id, userId, (check(player, item, userId)))
	elseif action == "Send" then
		if type(note) ~= "number" or Gifts.Notes[note] == nil or type(hidden) ~= "boolean" then return end
		sending[player] = true
		local ok, problem = pcall(send, player, item, userId, note, hidden)
		sending[player] = nil
		if not ok then warn(`[GiftService] {problem}`) end
		if problem then tell(player, "No", item.id, if ok then problem else "Failed") end
	end
end

function GiftService.start()
	Remotes.get("Gift").OnServerEvent:Connect(onGift)
	PlayerDataService.onLoaded(function(player, profile)
		local joined = os.time()
		GiftService.collect(player)
		task.wait(Gifts.LeftOver)
		for id, gift in profile.data.gifting or {} do
			if gift.at < joined then profile.data.gifting[id] = nil end
		end
	end)
	Players.PlayerRemoving:Connect(function(player) lastAt[player], sending[player], collecting[player] = nil, nil, nil end)
end

return GiftService
