--!strict
-- The exact chance of every skin in a case. The server picks with it and the client shows it, so the odds a player
-- reads are always the odds they get.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cases = require(script.Parent:WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any

export type Chance = { skin: string, rarity: string, chance: number } -- chance: 0 to 1

local CaseOdds = {}

function CaseOdds.rarity(skin: string): string?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local skins = assets and assets:FindFirstChild("Revolvers")
	local model = skins and skins:FindFirstChild(skin)
	local rarity = model and model:GetAttribute("Rarity")
	return if type(rarity) == "string" then rarity else nil
end

-- Stars for selling an extra copy of a skin; 0 when it isn't in a case, and so can't be sold.
function CaseOdds.sellPrice(skin: string): number
	for _, case in Cases.Cases do
		if table.find(case.Skins, skin) then return case.Duplicate or Cases.DuplicateStars[CaseOdds.rarity(skin) or ""] or 0 end
	end
	return 0
end

-- What this case can give, adding up to 1.
function CaseOdds.chances(caseId: string): { Chance }
	local case = Cases.Cases[caseId]
	local list: { Chance } = {}
	local count: { [string]: number } = {}
	for _, skin in case.Skins do
		local rarity = CaseOdds.rarity(skin)
		if rarity and (case.Odds[rarity] or 0) > 0 then
			table.insert(list, { skin = skin, rarity = rarity, chance = 0 })
			count[rarity] = (count[rarity] or 0) + 1
		end
	end
	local total = 0
	for rarity in count do total += case.Odds[rarity] end
	for _, entry in list do entry.chance = case.Odds[entry.rarity] / total / count[entry.rarity] end
	return list
end

-- The entry that `roll` (0 to 1) lands on; nil when the list is empty.
function CaseOdds.pick(list: { Chance }, roll: number): Chance?
	for _, entry in list do
		roll -= entry.chance
		if roll < 0 then return entry end
	end
	return list[#list] -- a roll of almost exactly 1, after rounding
end

return CaseOdds
