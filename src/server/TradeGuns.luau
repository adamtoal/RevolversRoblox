--!strict
-- The guns of a trade in players' saved data. Never yields. What makes a trade safe (PlayerDataService.decide, TradeService):
--   1. Both players' data gets data.trades[id] = true, "this trade isn't in here yet", and is saved.
--   2. One record of its own, written once, says whether the trade happened. That is the moment it becomes real.
--   3. settle() moves the guns and takes the mark away, both in the same data, so a save has either both or neither.
-- If the server dies in between, the mark is still in the saved data, and the next load (PlayerDataService) finishes the trade
-- the way the record says. While someone has a mark, nothing may take guns out of their data (selling, the owner's reset).
-- The record: { gives = { [userId as text] = { skin, ... } } }, or { cancelled = true }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cases = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any

local TradeGuns = {}

-- Only guns out of cases change hands: no level rewards, gifts, packs, outfits or deaths.
function TradeGuns.tradeable(skin: string): boolean
	for _, case in Cases.Cases do
		if table.find(case.Skins, skin) then return true end
	end
	return false
end

-- How many of a gun are saved for them. Not LoadoutService.owns: the game's owner may use every gun without having it.
function TradeGuns.count(data: any, skin: string): number
	local owned = type(data.owned) == "table" and data.owned.Revolvers
	if type(owned) ~= "table" or owned[skin] ~= true then return 0 end
	return 1 + (if type(data.spares) == "table" then data.spares[skin] or 0 else 0)
end

-- Every gun they could trade, and how many.
function TradeGuns.all(data: any): { [string]: number }
	local list: { [string]: number } = {}
	for skin in type(data.owned) == "table" and data.owned.Revolvers or {} do
		local count = TradeGuns.count(data, skin)
		if count > 0 and TradeGuns.tradeable(skin) then list[skin] = count end
	end
	return list
end

-- Whether they have all of these; a gun can be in the list more than once.
function TradeGuns.has(data: any, skins: { string }): boolean
	local need: { [string]: number } = {}
	for _, skin in skins do
		need[skin] = (need[skin] or 0) + 1
		if not TradeGuns.tradeable(skin) or need[skin] > TradeGuns.count(data, skin) then return false end
	end
	return true
end

local function setCount(data: any, skin: string, count: number)
	if type(data.owned) ~= "table" then data.owned = {} end
	if type(data.owned.Revolvers) ~= "table" then data.owned.Revolvers = {} end
	if type(data.spares) ~= "table" then data.spares = {} end
	data.owned.Revolvers[skin] = if count > 0 then true else nil
	data.spares[skin] = if count > 1 then count - 1 else nil
end

function TradeGuns.mark(data: any, id: string)
	if type(data.trades) ~= "table" then data.trades = {} end
	data.trades[id] = true
end

function TradeGuns.unmark(data: any, id: string)
	if type(data.trades) ~= "table" then return end
	data.trades[id] = nil
	if next(data.trades) == nil then data.trades = nil end
end

-- Puts a decided trade in one player's data, once: without the mark it does nothing.
function TradeGuns.settle(data: any, id: string, record: any, userId: number)
	if type(data.trades) ~= "table" or not data.trades[id] then return end
	if not record.cancelled then
		for giver, skins in record.gives do
			local change = if giver == tostring(userId) then -1 else 1
			for _, skin in skins do setCount(data, skin, math.max(TradeGuns.count(data, skin) + change, 0)) end
		end
	end
	TradeGuns.unmark(data, id)
end

return TradeGuns
