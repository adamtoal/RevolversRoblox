--!strict
-- Opens cases (all case code, server included: adamtoal). The server decides everything; the client only plays the result.
--   OpenCase(caseId, method, requestId) -> the server picks, records, SAVES, and only then answers with
--   CaseOpened(requestId, opening?, problem?). The roulette is just a show of that answer.
-- Methods: "Stars" can give a duplicate, turned into Stars. "Robux" never gives a skin the player owns.
-- DEVELOPERS ONLY for now, and nothing is charged. Before real purchases: decide what a Robux case does when
--   everything is owned, show CaseOdds before buying, and check PolicyService (docs/CASES.md).
-- requestId is made by the client, new for every opening. Sending the same one again gives the same result back, never a
--   second reward. The reward and its record are in one save, so there is never one without the other.
-- Saved: data.owned.Revolvers[skin] = true, and data.openings, the latest Cases.History openings.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CaseOdds = require(Shared:WaitForChild("CaseOdds") :: ModuleScript)
local Cases = require(Shared:WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any
local Data = require(Shared:WaitForChild("Config"):WaitForChild("Data") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local HitDebugService = require(script.Parent:WaitForChild("HitDebugService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

export type Opening = {
	id: string,
	request: string,
	case: string,
	method: string,
	skin: string,
	rarity: string,
	duplicate: boolean,
	stars: number, -- for a duplicate; 0 otherwise
	at: number, -- os.time()
}

local METHODS = { "Stars", "Robux" }

local CaseService = {}

local random = Random.new()
local busy: { [Player]: boolean } = {} -- plain tables, cleared on leave
local lastRequestAt: { [Player]: number } = {}
local unsaved: { [string]: boolean } = {} -- openings (by id) recorded here but not confirmed in the DataStore yet

-- The same people as the hit diagnostics: Studio, the game's owner, and the IDs listed in ServerStorage.
local function isDeveloper(player: Player): boolean
	return HitDebugService.activeFor(player)
end

local function validId(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= Cases.MaxIdLength and utf8.len(value) ~= nil
end

local function ownedSkins(data: any): { [string]: boolean }
	if type(data.owned) ~= "table" then data.owned = {} end
	if type(data.owned.Revolvers) ~= "table" then data.owned.Revolvers = {} end
	return data.owned.Revolvers
end

-- Decides and records an opening in memory. Must never yield: that is what keeps two requests from mixing.
local function record(data: any, caseId: string, method: string, requestId: string): (Opening?, string?)
	if type(data.openings) ~= "table" then data.openings = {} end
	for _, opening in data.openings do
		if opening.request == requestId then return opening, nil end
	end

	local owned = ownedSkins(data)
	local without = nil
	if method == "Robux" then
		without = table.clone(owned)
		without[Data.DefaultEquipped.Revolvers] = true
	end
	local won = CaseOdds.pick(CaseOdds.chances(caseId, without), random:NextNumber())
	if won == nil then return nil, "OwnsEverything" end

	local duplicate = owned[won.skin] == true or won.skin == Data.DefaultEquipped.Revolvers
	local opening: Opening = {
		id = HttpService:GenerateGUID(false),
		request = requestId,
		case = caseId,
		method = method,
		skin = won.skin,
		rarity = won.rarity,
		duplicate = duplicate,
		stars = if duplicate then Cases.DuplicateStars[won.rarity] or 0 else 0,
		at = os.time(),
	}
	owned[won.skin] = true
	-- Stars go here once they exist: add opening.stars to the player's balance in this same `data`, so they are saved
	-- with the opening and can't be paid twice.
	table.insert(data.openings, opening)
	while #data.openings > Cases.History do table.remove(data.openings, 1) end
	unsaved[opening.id] = true
	return opening, nil
end

-- Opens a case, or repeats an earlier answer. Returns the opening only once it is safely saved. Yields.
function CaseService.open(player: Player, caseId: string, method: string, requestId: string): (Opening?, string?)
	if busy[player] then return nil, "Busy" end
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving then return nil, "NotLoaded" end -- a reward here would be lost

	local opening, problem = record(profile.data, caseId, method, requestId)
	if opening == nil then return nil, problem end
	if unsaved[opening.id] then
		busy[player] = true
		local saved = PlayerDataService.saveNow(player)
		busy[player] = nil
		-- The reward stays recorded, and asking again with the same requestId saves and returns it.
		if not saved then return nil, "NotSaved" end
		unsaved[opening.id] = nil
	end
	return opening, nil
end

local function onOpenCase(player: Player, caseId: unknown, method: unknown, requestId: unknown)
	if not isDeveloper(player) then return end
	if not validId(caseId) or not validId(requestId) or Cases.Cases[caseId] == nil then return end
	if type(method) ~= "string" or not table.find(METHODS, method) then return end
	local now = os.clock()
	if now - (lastRequestAt[player] or -math.huge) < Cases.RequestCooldown then return end
	lastRequestAt[player] = now

	local opening, problem = CaseService.open(player, caseId :: string, method, requestId :: string)
	if player.Parent then Remotes.get("CaseOpened"):FireClient(player, requestId, opening, problem) end
end

-- Developers: forget every skin won, to test again from nothing.
local function onResetCases(player: Player)
	local profile = PlayerDataService.get(player)
	if not isDeveloper(player) or profile == nil or busy[player] then return end
	profile.data.owned, profile.data.openings = {}, {}
	PlayerDataService.markDirty(player)
end

-- Mistakes in Config/Cases, said once in the server Output.
local function checkConfig()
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
		busy[player], lastRequestAt[player] = nil, nil
	end)
	Remotes.get("OpenCase").OnServerEvent:Connect(onOpenCase)
	Remotes.get("ResetCases").OnServerEvent:Connect(onResetCases)
end

return CaseService
