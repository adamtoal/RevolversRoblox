--!strict
-- Gives a new bot its name, level and looks, as attributes on its record. It keeps them until it leaves; nothing is saved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local BotPeople = require(Config:WaitForChild("BotPeople") :: ModuleScript)
local Data = require(Config:WaitForChild("Data") :: ModuleScript) :: any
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

function Identity.give(bot: Instance)
	bot:SetAttribute("DisplayName", nextName())
	local own = level()
	bot:SetAttribute("Level", own)
	bot:SetAttribute("EquippedRevolvers", skin(own))
	bot:SetAttribute("EquippedEliminations", roll(BotPeople.Deaths) or Data.DefaultEquipped.Eliminations)
end

return Identity
