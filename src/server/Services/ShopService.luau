--!strict
-- Sells what costs Robux (cases, Stars, deaths, outfits) and the deaths and outfits that cost Stars (all shop code: adamtoal). Cases for Stars: CaseService.
--   BuyItem(id) -> takes the Stars, or opens Roblox's own purchase window. Answered with Bought(id, problem?, test?).
-- What was bought is only given in `receive`, when Roblox says it was paid, also if that was in another server or outside the
--   game. The receipt is written into the player's data in the same step as what it gives and both are saved BEFORE Roblox is told
--   it is done, so nothing is given twice or lost.
-- Cases for Robux are paid random items, and so is a case for Stars that were bought: neither cases nor Stars are sold to a
--   player whose country restricts them (attribute PaidRandom). They still get every case for Stars they earned. Whoever ever bought
--   Stars (data.paidStars) gets no case for Stars while that attribute is off (CaseService).
-- The VIP pass is a gamepass: Roblox remembers who owns it, so nothing is saved here. The attribute VIP says it, asked again at every match.
-- An item without a product yet (Config: Product = 0) can't be bought in the real game. In Studio it is given for free, through the same code.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Products = require(Shared:WaitForChild("Products") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Shop = require(Shared:WaitForChild("Config"):WaitForChild("Shop") :: ModuleScript) :: any
local CaseService = require(script.Parent:WaitForChild("CaseService") :: ModuleScript)
local FunnelService = require(script.Parent:WaitForChild("FunnelService") :: ModuleScript)
local GiftService = require(script.Parent:WaitForChild("GiftService") :: ModuleScript)
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local ProgressService = require(script.Parent:WaitForChild("ProgressService") :: ModuleScript)

local ShopService = {}

local lastBuyAt: { [Player]: number } = {} -- plain table, cleared on leave

local function answer(player: Player, id: string, problem: string?, test: boolean?)
	if player.Parent then Remotes.get("Bought"):FireClient(player, id, problem, test) end
end

-- Puts an item in the player's data. Never yields.
local function give(player: Player, data: any, item: any)
	if item.tab then
		LoadoutService.unlock(player, item.tab, item.id)
	elseif item.gives then
		for _, gift in item.gives do LoadoutService.unlock(player, gift[1], gift[2]) end
	elseif item.kind == "Stars" then
		ProgressService.addBought(player, data, item.count)
	else
		CaseService.give(player, data, item.case, item.count)
	end
end

-- Gives what a receipt paid for, once. Returns true when it is safely saved: only then may Roblox forget the receipt. Yields.
local function receive(player: Player, item: any, purchaseId: string, test: boolean): boolean
	while player.Parent and PlayerDataService.get(player) == nil do task.wait(0.2) end
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving then return false end
	local data = profile.data
	if type(data.receipts) ~= "table" then data.receipts = {} end
	local gift = if table.find(data.receipts, purchaseId) then nil else GiftService.waiting(data, item.id)
	if gift and not GiftService.deliver(player, gift, item, purchaseId) then return false end -- yields; can safely be done again
	if not table.find(data.receipts, purchaseId) then
		table.insert(data.receipts, purchaseId)
		while #data.receipts > Shop.ReceiptHistory do table.remove(data.receipts, 1) end
		if gift then
			GiftService.sent(player, data, item.id)
		else
			give(player, data, item)
			answer(player, item.id, nil, test)
		end
		FunnelService.paid(player)
	end
	return PlayerDataService.saveNow(player)
end

local function onReceipt(info: any): Enum.ReceiptDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local item = Products.byProduct[info.ProductId]
	if item == nil then warn(`[ShopService] product {info.ProductId} was paid for but isn't in the config: it waits until it is`) end
	if player == nil or item == nil then return Enum.ReceiptDecision.NotProcessedYet end
	return if receive(player, item, info.PurchaseId, false) then Enum.ReceiptDecision.Processed else Enum.ReceiptDecision.NotProcessedYet
end

local function buyWithStars(player: Player, data: any, item: any): string?
	local progress = ProgressService.of(data)
	if progress.stars < item.stars then return "TooFewStars" end
	progress.stars -= item.stars
	give(player, data, item)
	ProgressService.publish(player)
	return nil
end

local function onBuyItem(player: Player, id: unknown)
	local item = if type(id) == "string" then Products.items[id] else nil
	if item == nil or item.kind == "Bundle" or item.kind == "Pack" then return end -- those are only given for old receipts
	local now = os.clock()
	if now - (lastBuyAt[player] or -math.huge) < Shop.BuyCooldown then return end
	lastBuyAt[player] = now

	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving then return answer(player, item.id, "NotLoaded") end
	if item.pass then
		if player:GetAttribute(item.id) then return answer(player, item.id, "Owned") end
		player:SetAttribute("RobuxWindow", true)
		return MarketplaceService:PromptGamePassPurchase(player, item.pass)
	end
	if item.tab then
		if LoadoutService.owns(player, item.tab, item.id) then return answer(player, item.id, "Owned") end
		if item.stars then return answer(player, item.id, buyWithStars(player, profile.data, item)) end
	elseif not player:GetAttribute("PaidRandom") then
		return answer(player, item.id, "Restricted")
	end
	if player:GetAttribute("RobuxWindow") or not GiftService.forget(player, item.id) then return answer(player, item.id, "Waiting") end -- it is for themselves now
	if item.product ~= 0 then
		player:SetAttribute("RobuxWindow", true) -- the client shows nothing behind Roblox's window (Ui/RobuxWindow)
		MarketplaceService:PromptProductPurchase(player, item.product)
	elseif RunService:IsStudio() then
		receive(player, item, "Studio-" .. HttpService:GenerateGUID(false), true)
	else
		answer(player, item.id, "NotForSale")
	end
end

-- Whether cases, and Stars to get them with, may be sold to this player for Robux. Not until Roblox has said so.
local function checkPolicy(player: Player)
	player:SetAttribute("PaidRandom", false)
	for attempt = 1, Shop.PolicyAttempts do
		local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if ok then
			if player.Parent then
				player:SetAttribute("PaidRandom", policy.ArePaidRandomItemsRestricted == false)
				player:SetAttribute("MayTrade", policy.IsPaidItemTradingAllowed == true) -- TradeService
			end
			return
		end
		task.wait(2 ^ attempt)
		if player.Parent == nil then return end
	end
	warn(`[ShopService] no policy info for {player.Name}: no cases or Stars for Robux this session`)
end

-- Asks Roblox whether this player owns the VIP pass. When it can't say, everything stays as it was until the next match.
local function checkVip(player: Player)
	for attempt = 1, Shop.PolicyAttempts do
		local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, Shop.Passes.VIP.Pass)
		if player.Parent == nil then return end
		if ok then
			local pretended = RunService:IsStudio() and player:GetAttribute("VIP") -- bought in a test: Roblox doesn't know of it
			player:SetAttribute("VIP", if owns or pretended then true else nil)
			return
		end
		task.wait(2 ^ attempt)
	end
	warn(`[ShopService] can't see whether {player.Name} owns the VIP pass`)
end

local function onPassClosed(player: Player, pass: number, bought: boolean)
	player:SetAttribute("RobuxWindow", nil)
	if not bought or pass ~= Shop.Passes.VIP.Pass or player:GetAttribute("VIP") then return end
	if RunService:IsStudio() then player:SetAttribute("VIP", true) else checkVip(player) end -- never on the word of this event alone
	if player:GetAttribute("VIP") then
		answer(player, "VIP", nil, RunService:IsStudio())
		FunnelService.paid(player)
	end
end

function ShopService.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPassClosed)
	local round = ReplicatedStorage:WaitForChild("Round")
	round:GetAttributeChangedSignal("State"):Connect(function() -- for who bought it on the website meanwhile
		if round:GetAttribute("State") ~= "Playing" then return end
		for _, player in Players:GetPlayers() do task.spawn(checkVip, player) end
	end)
	MarketplaceService:BindReceiptHandler(Enum.ReceiptType.DeveloperProduct, onReceipt)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, product: number, bought: boolean) -- closed; only a receipt says that it was paid
		local player = Players:GetPlayerByUserId(userId)
		if player == nil then return end
		player:SetAttribute("RobuxWindow", nil)
		local item = Products.byProduct[product]
		if item then GiftService.closed(player, item.id, bought) end
	end)
	Remotes.get("BuyItem").OnServerEvent:Connect(onBuyItem)
	for _, check in { checkPolicy, checkVip } do
		Players.PlayerAdded:Connect(check)
		for _, player in Players:GetPlayers() do task.spawn(check, player) end
	end
	Players.PlayerRemoving:Connect(function(player) lastBuyAt[player] = nil end)
end

return ShopService
