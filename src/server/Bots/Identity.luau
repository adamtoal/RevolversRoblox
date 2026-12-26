--!strict
-- Gives a new bot its name, level and looks, as attributes on its record. It keeps them until it leaves; nothing is saved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local BotPeople = require(Config:WaitForChild("BotPeople") :: ModuleScript)
local Data = require(Config:WaitForChild("Data") :: ModuleScript) :: any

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

local function skin(): string
	local rarity = roll(BotPeople.Skins)
	local fitting = {}
	for _, model in ReplicatedStorage.Assets.Revolvers:GetChildren() do
		if rarity and model:GetAttribute("Rarity") == rarity then table.insert(fitting, model.Name) end
	end
	return if #fitting > 0 then fitting[random:NextInteger(1, #fitting)] else Data.DefaultEquipped.Revolvers
end

function Identity.give(bot: Instance)
	bot:SetAttribute("DisplayName", nextName())
	bot:SetAttribute("Level", level())
	bot:SetAttribute("EquippedRevolvers", skin())
	bot:SetAttribute("EquippedEliminations", roll(BotPeople.Deaths) or Data.DefaultEquipped.Eliminations)
end

return Identity
