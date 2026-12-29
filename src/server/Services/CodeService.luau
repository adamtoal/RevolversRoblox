--!strict
-- Codes for free things, each once per player unless it says Unlimited (adamtoal). RedeemCode(text) -> CodeResult(worked, message).
-- The codes come from the live configs, where only the server can read them (Config/Codes, docs/CODES.md); a change there reaches
-- running servers within minutes. A code with a mistake in it gives nothing and isn't used up; the mistake is in the server Output.
-- Saved: data.codes[CODE] = true, in the same step as what the code gives, so it is never given twice or lost.

local ConfigService = game:GetService("ConfigService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Cases = require(Config:WaitForChild("Cases") :: ModuleScript) :: any
local Codes = require(Config:WaitForChild("Codes") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local CaseService = require(script.Parent:WaitForChild("CaseService") :: ModuleScript)
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local ProgressService = require(script.Parent:WaitForChild("ProgressService") :: ModuleScript)

local ITEMS = { -- lists of names in a code: the Loadout tab and what the player is told
	Guns = { tab = "Revolvers", word = "gun" },
	Outfits = { tab = "Characters", word = "outfit" },
	Deaths = { tab = "Eliminations", word = "death" },
}

local CodeService = {}

local lastTryAt: { [Player]: number } = {} -- plain table, cleared on leave
local snapshot: any = nil

local function clean(text: string): string
	return (text:gsub("%s", ""):upper())
end

-- All codes, or nil when Roblox can't be reached. May yield.
local function allCodes(): any
	if snapshot == nil then
		local ok, result = pcall(function() return ConfigService:GetConfigAsync() end)
		if not ok then
			warn(`[CodeService] couldn't load the codes: {result}`)
			return nil
		end
		if snapshot == nil then
			snapshot = result
			result.UpdateAvailable:Connect(function() result:Refresh() end)
		end
	end
	local codes = snapshot:GetValue(Codes.ConfigKey)
	return if type(codes) == "table" then codes else {}
end

local function find(codes: any, code: string): any
	for name, gift in codes do
		if type(name) == "string" and clean(name) == code then return gift end
	end
	return nil
end

local function whole(value: any): number
	assert(type(value) == "number" and value > 0 and value % 1 == 0 and value < 2 ^ 53, `{value} is not a whole number above 0`)
	return value
end

local function amountOf(value: any): number
	assert(whole(value) < 1e9, `{value} is too much`)
	return value
end

-- What a code gives: what to call it, and the steps that give it. Errors on any mistake, before anything is given.
local function read(gift: any): ({ string }, { (Player, any) -> () })
	assert(type(gift) == "table", "it isn't a list of gifts")
	local names, steps = {}, {}
	for kind, value in gift do
		if kind == "Ends" then
			continue
		elseif kind == "Only" then
			assert(type(value) == "table" and #value > 0, "Only is not a list of user IDs")
			for _, id in value do whole(id) end
		elseif kind == "Unlimited" then
			assert(type(value) == "boolean", "Unlimited is not true or false")
		elseif kind == "Stars" or kind == "XP" then
			local amount, field = amountOf(value), if kind == "Stars" then "stars" else "xp"
			table.insert(names, `{amount} {kind}`)
			table.insert(steps, function(_, data) ProgressService.of(data)[field] += amount end)
		elseif kind == "Cases" then
			for id, count in value do
				local case = assert(Cases.Cases[id], `no case "{id}"`)
				local many = amountOf(count)
				table.insert(names, `{many} {case.DisplayName} {if many == 1 then "Case" else "Cases"}`)
				table.insert(steps, function(player, data) CaseService.give(player, data, id, many) end)
			end
		else
			local about = assert(ITEMS[kind], `"{kind}" is not something a code can give`)
			for _, name in value do
				local item = assert(LoadoutService.item(about.tab, name), `no {about.word} "{name}"`)
				table.insert(names, `the {item:GetAttribute("DisplayName") or name} {about.word}`)
				table.insert(steps, function(player) LoadoutService.unlock(player, about.tab, name) end)
			end
		end
	end
	assert(#steps > 0, "it gives nothing")
	return names, steps
end

local function ended(gift: any): boolean
	if gift.Ends == nil then return false end
	return os.time() > DateTime.fromIsoDate(`{gift.Ends}T23:59:59Z`).UnixTimestamp
end

local function redeem(player: Player, code: string): (boolean, string)
	local codes = allCodes()
	local profile = PlayerDataService.get(player)
	if codes == nil or profile == nil or not profile.saving then return false, "Can't check codes right now. Try again soon." end
	local gift = find(codes, code)
	-- Someone else's code looks like no code. A mistake in Only shuts everyone out.
	if gift == nil or (type(gift) == "table" and gift.Only ~= nil and not (type(gift.Only) == "table" and table.find(gift.Only, player.UserId))) then
		return false, "That code doesn't exist."
	end
	local data = profile.data
	if type(data.codes) ~= "table" then data.codes = {} end
	local unlimited = type(gift) == "table" and gift.Unlimited == true
	if data.codes[code] and not unlimited then return false, "You already used that code." end
	local ok, over, names, steps = pcall(function() return ended(gift), read(gift) end)
	if not ok then
		warn(`[CodeService] {code}: {over}`)
		return false, "That code isn't working right now."
	end
	if over then return false, "That code has ended." end

	-- No yielding from here on.
	if not unlimited then data.codes[code] = true end
	for _, step in steps do step(player, data) end
	PlayerDataService.markDirty(player)
	ProgressService.publish(player)
	local last = table.remove(names) :: string
	return true, `You got {if #names > 0 then table.concat(names, ", ") .. " and " else ""}{last}!`
end

local function onRedeem(player: Player, text: unknown)
	if type(text) ~= "string" or #text > Codes.MaxLength * 4 or utf8.len(text) == nil then return end
	local now = os.clock()
	if now - (lastTryAt[player] or -math.huge) < Codes.Cooldown then return end
	lastTryAt[player] = now
	local code = clean(text)
	if code == "" then return end
	local worked, message = redeem(player, code)
	if player.Parent then Remotes.get("CodeResult"):FireClient(player, worked, message) end
end

function CodeService.start()
	Remotes.get("RedeemCode").OnServerEvent:Connect(onRedeem)
	Players.PlayerRemoving:Connect(function(player) lastTryAt[player] = nil end)
	task.spawn(function() -- said once at the start, so a mistake shows before a player finds it
		for name, gift in allCodes() or {} do
			local ok, problem = pcall(function() return ended(gift), read(gift) end)
			if not ok then warn(`[CodeService] {name}: {problem}`) end
		end
	end)
end

return CodeService
