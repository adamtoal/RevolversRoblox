--!strict
-- Gives a new bot its name, level, looks and what its profile says, as attributes on its record. It keeps them until it leaves; nothing is saved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local BotPeople = require(Config:WaitForChild("BotPeople") :: ModuleScript)
local Data = require(Config:WaitForChild("Data") :: ModuleScript) :: any
local Levels = require(Shared:WaitForChild("Levels") :: ModuleScript) :: any
local Mastery = require(Shared:WaitForChild("Mastery") :: ModuleScript)
local Progress = require(Config:WaitForChild("Progress") :: ModuleScript) :: any
local LevelRewards = require(Shared:WaitForChild("LevelRewards") :: ModuleScript)

local Identity = {}

local random = Random.new()
local names = table.clone(BotPeople.Names) :: { string } -- the used ones go to the end
random:Shuffle(names)

local function nextName(): string
	local here: { [string]: boolean } = {}
	for _, player in Players:GetPlayers() do
		here[player.Name:lower()], here[player.DisplayName:lower()] = true, true
	end
	for i, name in names do
		if not here[name:lower()] then
			table.insert(names, table.remove(names, i) :: string)
			return name
		end
	end
	return names[1]
end

local function level(): number
	local sum, count = 0, 0
	for _, player in Players:GetPlayers() do
		local own = player:GetAttribute("Level")
		if type(own) == "number" then sum, count = sum + own, count + 1 end
	end
	local average = if count > 0 then sum // count else 1
	return math.max(average + random:NextInteger(BotPeople.LevelNear[1], BotPeople.LevelNear[2]), 1)
end

-- One of the choices by its chance, or nil.
local function roll(chances: { [string]: number }): string?
	local at = random:NextNumber()
	for name, chance in chances do
		at -= chance
		if at < 0 then return name end
	end
	return nil
end

-- A gun from the level rewards only at a level that has it.
local function skin(own: number): string
	local rarity = roll(BotPeople.Skins)
	local fitting = {}
	for _, model in ReplicatedStorage.Assets.Revolvers:GetChildren() do
		if rarity and model:GetAttribute("Rarity") == rarity and (LevelRewards.levelOf("Revolvers", model.Name) or 0) <= own then table.insert(fitting, model.Name) end
	end
	return if #fitting > 0 then fitting[random:NextInteger(1, #fitting)] else Data.DefaultEquipped.Revolvers
end

-- Numbers that fit the level: its XP is what the kills and matches would have paid.
local function history(bot: Instance, own: number, gun: string)
	local low, high = Levels.total(own), Levels.total(own + 1)
	local xp = random:NextNumber(low, high)
	local kills = math.floor(xp * BotPeople.KillShare / Progress.KillXP)
	local matches = xp * (1 - BotPeople.KillShare) / (Progress.MatchXP + Progress.WinXP / 2)
	bot:SetAttribute("Wins", math.floor(matches * random:NextNumber(BotPeople.WinRate[1], BotPeople.WinRate[2])))
	bot:SetAttribute("BestStreak", math.min(kills, math.round(BotPeople.Streak * math.sqrt(own) * random:NextNumber(0.8, 1.3))))
	local left = kills
	for _, name in { gun, Data.DefaultEquipped.Revolvers, skin(own) } do -- the same gun twice just has more of them
		local part = math.ceil(left * random:NextNumber(0.5, 0.85))
		if part > 0 then Mastery.set(bot, name, (Mastery.get(bot, name)) + part) end
		left -= part
	end
	if left > 0 then Mastery.set(bot, gun, (Mastery.get(bot, gun)) + left) end
end

function Identity.give(bot: Instance)
	bot:SetAttribute("DisplayName", nextName())
	local own = level()
	bot:SetAttribute("Level", own)
	local gun = skin(own)
	bot:SetAttribute("EquippedRevolvers", gun)
	history(bot, own, gun)
	bot:SetAttribute("EquippedEliminations", roll(BotPeople.Deaths) or Data.DefaultEquipped.Eliminations)
end

return Identity
