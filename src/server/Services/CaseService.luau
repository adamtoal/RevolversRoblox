--!strict
-- Gives, sells and opens cases (all case code, server included: adamtoal). The server decides everything; the client only plays the result.
--   OpenCase(caseId, method, requestId, count?) -> the server picks, records, SAVES, and only then answers with
--   CaseOpened(requestId, openings?, problem?). The roulette is just a show of that answer.
-- Method "Owned", the only one, uses up cases the player has, one or several at once (Cases.OpenCounts), and can give
--   a skin again: that one is kept as an extra copy, which SellGun(skin) turns into Stars.
-- Cases come from the daily punch card (PunchCard), BuyCase (for Stars) and Robux (ShopService,
--   through CaseService.give). All change the player's data in one step without yielding, so what is paid and what is given
--   are always saved together.
-- requestId is made by the client, new for every opening. Sending the same one again gives the same result back, never a
--   second reward. The case used up, the rewards and their record are in one save, so there is never one without the others.
-- Saved: data.cases[caseId] = how many, data.owned.Revolvers[skin] = true, data.spares[skin] = extra copies besides that one, and data.openings, the latest Cases.History openings.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CaseOdds = require(Shared:WaitForChild("CaseOdds") :: ModuleScript)
local Cases = require(Shared:WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any
local Products = require(Shared:WaitForChild("Products") :: ModuleScript)
local Progress = require(Shared:WaitForChild("Config"):WaitForChild("Progress") :: ModuleScript) :: any
local isAdmin = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Admin") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService") :: ModuleScript)
local MasteryService = require(script.Parent:WaitForChild("MasteryService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local ProgressService = require(script.Parent:WaitForChild("ProgressService") :: ModuleScript)

export type Opening = {
	id: string,
	request: string,
	case: string,
	method: string,
	skin: string,
	rarity: string,
	duplicate: boolean,
	copies: number, -- how many of it the player has now
	at: number, -- os.time()
}

local CaseService = {}

local random = Random.new()
local busy: { [Player]: boolean } = {} -- plain tables, cleared on leave
local lastRequestAt: { [Player]: number } = {}
local lastBuyAt: { [Player]: number } = {}
local lastSellAt: { [Player]: number } = {}
local unsaved: { [string]: boolean } = {} -- requests (by their first opening) recorded here but not confirmed in the DataStore yet

local function validId(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= Cases.MaxIdLength and utf8.len(value) ~= nil
end

local function ownedSkins(data: any): { [string]: boolean }
	if type(data.owned) ~= "table" then data.owned = {} end
	if type(data.owned.Revolvers) ~= "table" then data.owned.Revolvers = {} end
	return data.owned.Revolvers
end

-- Copies of each skin besides the first; none are left out.
local function spareSkins(data: any): { [string]: number }
	if type(data.spares) ~= "table" then data.spares = {} end
	return data.spares
end

-- How many of each case the player has.
local function ownedCases(data: any): { [string]: number }
	if type(data.cases) ~= "table" then data.cases = {} end
	return data.cases
end

-- Tells the player's menus what they own now. Call it whenever their cases or guns changed.
function CaseService.sendState(player: Player)
	local profile = PlayerDataService.get(player)
	if profile and player.Parent then
		Remotes.get("CaseState"):FireClient(player, ownedCases(profile.data), ownedSkins(profile.data))
		LoadoutService.refresh(player) -- a skin won can be equipped from now on
	end
end

-- Decides and records `count` openings in memory. Must never yield: that is what keeps two requests from mixing.
local function record(data: any, caseId: string, method: string, requestId: string, count: number): ({ Opening }?, string?)
	if type(data.openings) ~= "table" then data.openings = {} end
	local openings: { Opening } = {}
	for _, opening in data.openings do
		if opening.request == requestId then table.insert(openings, opening) end
	end
	if #openings > 0 then return openings, nil end

	local owned, spares, cases = ownedSkins(data), spareSkins(data), ownedCases(data)
	if (cases[caseId] or 0) < count then return nil, "NoCase" end
	local chances = CaseOdds.chances(caseId)
	local left = cases[caseId] - count
	cases[caseId] = if left > 0 then left else nil
	for _ = 1, count do
		local won = CaseOdds.pick(chances, random:NextNumber()) :: any
		local duplicate = owned[won.skin] == true
		if duplicate then spares[won.skin] = (spares[won.skin] or 0) + 1 end
		local opening: Opening = {
			id = HttpService:GenerateGUID(false),
			request = requestId,
			case = caseId,
			method = method,
			skin = won.skin,
			rarity = won.rarity,
			duplicate = duplicate,
			copies = 1 + (spares[won.skin] or 0),
			at = os.time(),
		}
		owned[won.skin] = true
		table.insert(data.openings, opening)
		table.insert(openings, opening)
	end
	while #data.openings > Cases.History do table.remove(data.openings, 1) end
	unsaved[openings[1].id] = true
	return openings, nil
end

-- Opens cases, or repeats an earlier answer. Returns the openings only once they are safely saved. Yields.
function CaseService.open(player: Player, caseId: string, method: string, requestId: string, count: number): ({ Opening }?, string?)
	if busy[player] then return nil, "Busy" end
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving then return nil, "NotLoaded" end -- a reward here would be lost

	local openings, problem = record(profile.data, caseId, method, requestId, count)
	if openings == nil then return nil, problem end
	local first = openings[1].id
	if unsaved[first] then
		busy[player] = true
		local saved = PlayerDataService.saveNow(player)
		busy[player] = nil
		-- The rewards stay recorded, and asking again with the same requestId saves and returns them.
		if not saved then return nil, "NotSaved" end
		unsaved[first] = nil
	end
	return openings, nil
end

local function onOpenCase(player: Player, caseId: unknown, method: unknown, requestId: unknown, count: unknown)
	if not validId(caseId) or not validId(requestId) or Cases.Cases[caseId] == nil then return end
	if method ~= "Owned" then return end
	local many = if count == nil then 1 else count
	if type(many) ~= "number" or not table.find(Cases.OpenCounts, many) then return end
	local now = os.clock()
	if now - (lastRequestAt[player] or -math.huge) < Cases.RequestCooldown then return end
	lastRequestAt[player] = now

	local openings, problem = CaseService.open(player, caseId :: string, method :: string, requestId :: string, many)
	if player.Parent then
		CaseService.sendState(player)
		ProgressService.publish(player)
		Remotes.get("CaseOpened"):FireClient(player, requestId, openings, problem)
	end
end

-- More of a case, once whatever it costs has been taken from the same data. Never yields.
function CaseService.give(player: Player, data: any, caseId: string, count: number)
	local cases = ownedCases(data)
	if count > 0 then cases[caseId] = (cases[caseId] or 0) + count end
	PlayerDataService.markDirty(player)
	CaseService.sendState(player)
	ProgressService.publish(player)
end

-- Today's punch on the daily punch card, with its reward. The screen sees the answer in the attributes PunchDay and Punches.
local function onPunchCard(player: Player)
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving then return end
	local progress, today = ProgressService.of(profile.data), ProgressService.today()
	if progress.dailyCase >= today then return end
	progress.dailyCase = today
	progress.punches = progress.punches % #Progress.PunchCard + 1 -- after a full card, the first day of a new one
	local reward = Progress.PunchCard[progress.punches]
	progress.stars += reward.Stars or 0
	CaseService.give(player, profile.data, Progress.PunchCase, reward.Cases or 0)
end

-- One case for its price in Stars. The menu sees the answer in CaseState and the Stars attribute.
local function onBuyCase(player: Player, caseId: unknown)
	if not validId(caseId) or Cases.Cases[caseId] == nil then return end
	local now = os.clock()
	if now - (lastBuyAt[player] or -math.huge) < Cases.BuyCooldown then return end
	lastBuyAt[player] = now
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving then return end
	if profile.data.paidStars and not player:GetAttribute("PaidRandom") then -- bought Stars, in a country where that makes this a paid random item
		Remotes.get("Bought"):FireClient(player, caseId, "Restricted")
		return
	end
	local progress, price = ProgressService.of(profile.data), Cases.Cases[caseId].Price.Stars
	if progress.stars < price then return end
	progress.stars -= price
	CaseService.give(player, profile.data, caseId :: string, 1)
end

-- One extra copy for Stars. The last one can't be sold. The menu sees the answer in Shared/Owned and the Stars attribute.
local function onSellGun(player: Player, skin: unknown)
	if not validId(skin) then return end
	local now = os.clock()
	if now - (lastSellAt[player] or -math.huge) < Cases.SellCooldown then return end
	lastSellAt[player] = now
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving or profile.data.trades then return end -- trades: one is being saved (Server/TradeGuns)
	local spares, price = spareSkins(profile.data), CaseOdds.sellPrice(skin :: string)
	local extra = spares[skin :: string] or 0
	if extra < 1 or price <= 0 then return end
	spares[skin :: string] = if extra > 1 then extra - 1 else nil
	ProgressService.of(profile.data).stars += price
	PlayerDataService.markDirty(player)
	CaseService.sendState(player)
	ProgressService.publish(player)
end

-- The owner: every gun out of a case that isn't in their data yet, some of every case and Stars, to test with.
-- They may use every gun anyway (LoadoutService.owns); this makes them really theirs, so they can be traded.
local function onGiveCases(player: Player)
	local profile = PlayerDataService.get(player)
	if not isAdmin(player) or profile == nil then return end
	local cases = ownedCases(profile.data)
	local owned = ownedSkins(profile.data)
	for caseId, case in Cases.Cases do
		cases[caseId] = (cases[caseId] or 0) + Cases.GiveAmount
		for _, skin in case.Skins do owned[skin] = true end
	end
	ProgressService.of(profile.data).stars += Progress.GiveStars
	PlayerDataService.markDirty(player)
	CaseService.sendState(player)
	ProgressService.publish(player)
end

-- What the player owns of the things that are sold for Robux by name: deaths, outfits and packs.
local function paidItems(owned: any): { [string]: { [string]: boolean } }
	local kept: { [string]: { [string]: boolean } } = {}
	for _, item in Products.items do
		if item.robux == nil then continue end
		for _, gift in item.gives or (if item.tab then { { item.tab, item.id } } else {}) do
			local tab, name = gift[1], gift[2]
			if type(owned) ~= "table" or type(owned[tab]) ~= "table" or not owned[tab][name] then continue end
			kept[tab] = kept[tab] or {}
			kept[tab][name] = true
		end
	end
	return kept
end

-- The owner: forget every case, skin, level, Star, quest, gun kill, used code and the punch card, to test again from nothing.
-- Deaths, outfits and packs bought with Robux stay, and so do the settings and the receipts.
local function onResetCases(player: Player)
	local profile = PlayerDataService.get(player)
	if not isAdmin(player) or profile == nil or busy[player] or profile.data.trades then return end
	profile.data.owned, profile.data.openings, profile.data.cases = paidItems(profile.data.owned), {}, {}
	profile.data.spares = nil
	profile.data.progress, profile.data.guns, profile.data.codes = nil, nil, nil
	PlayerDataService.markDirty(player)
	CaseService.sendState(player)
	MasteryService.publish(player)
	ProgressService.publish(player)
end

-- Mistakes in Config/Cases, said once in the server Output.
local function checkConfig()
	if Cases.Cases[Progress.PunchCase] == nil then warn(`[CaseService] no case "{Progress.PunchCase}" for the punch card (Config/Progress)`) end
	for caseId, case in Cases.Cases do
		for _, skin in case.Skins do
			local rarity = CaseOdds.rarity(skin)
			if rarity == nil then
				warn(`[CaseService] {caseId}: no skin "{skin}" with a Rarity in Assets.Revolvers`)
			elseif (case.Odds[rarity] or 0) <= 0 then
				warn(`[CaseService] {caseId}: "{skin}" is {rarity}, which has no odds in this case, so it can never drop`)
			elseif Cases.DuplicateStars[rarity] == nil then
				warn(`[CaseService] no DuplicateStars for {rarity}`)
			end
		end
	end
end

function CaseService.start()
	checkConfig()
	Players.PlayerRemoving:Connect(function(player)
		busy[player], lastRequestAt[player], lastBuyAt[player], lastSellAt[player] = nil, nil, nil, nil
	end)
	Remotes.get("OpenCase").OnServerEvent:Connect(onOpenCase)
	Remotes.get("PunchCard").OnServerEvent:Connect(onPunchCard)
	Remotes.get("BuyCase").OnServerEvent:Connect(onBuyCase)
	Remotes.get("SellGun").OnServerEvent:Connect(onSellGun)
	Remotes.get("GiveCases").OnServerEvent:Connect(onGiveCases)
	Remotes.get("ResetCases").OnServerEvent:Connect(onResetCases)
	PlayerDataService.onLoaded(CaseService.sendState)
end

return CaseService
