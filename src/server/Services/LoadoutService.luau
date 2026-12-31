--!strict
-- What each player has equipped: their revolver skin and their elimination (the death their victims play).
--   The Loadout menu (adamtoal's LoadoutController) sends Equip(tab, itemName):
--     tab "Revolvers": itemName is a model in ReplicatedStorage.Assets.Revolvers
--     tab "Eliminations": itemName is a module in ReplicatedStorage.Assets.Effects.DeathEffects
--     tab "Characters": itemName is an outfit in ReplicatedStorage.Assets.Outfits (Shared/Outfits)
--   Accepted choices go into the player attributes EquippedRevolvers, EquippedEliminations and EquippedCharacters (the menu
--   shows whatever these say, so a refused request gets no reply) and are saved (PlayerDataService).
--   RevolverService gives the equipped skin at each spawn, so a change during a match shows on the next
--   spawn. SpawnService puts the outfit on: at once in the lobby, in a match on the next spawn. ShotService sends the killer's elimination with Eliminated.
-- Outfits, skins that are in a case, deaths that are in the shop, level rewards and everything Secret must be won, bought or earned first (data.owned[tab][itemName]); everything else
--   is free. The menus read what a player owns from Shared/Owned.
-- A gift for certain players: the attribute OnlyFor on its model, their user IDs with commas between. Only they and the game's owner
--   can have it, whatever is saved, and nobody else sees it in the Loadout.
-- Attributes are set to the defaults on join, then to the saved choices once they've loaded; a saved item
-- that no longer exists is replaced by the default.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = require(Shared:WaitForChild("Config"):WaitForChild("Data") :: ModuleScript)
local Cases = require(Shared:WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any
local Shop = require(Shared:WaitForChild("Config"):WaitForChild("Shop") :: ModuleScript) :: any
local LevelRewards = require(Shared:WaitForChild("LevelRewards") :: ModuleScript)
local isAdmin = require(Shared:WaitForChild("Admin") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Owned = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Owned") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

local TABS = { "Revolvers", "Eliminations", "Characters" }

local LoadoutService = {}

local lastRequestAt: { [Player]: number } = {} -- plain table, cleared on leave

-- The folder whose children are the items of a tab.
local function itemsFor(tab: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if assets == nil then return nil end
	if tab == "Revolvers" then
		return assets:FindFirstChild("Revolvers")
	end
	if tab == "Characters" then
		return assets:FindFirstChild("Outfits")
	end
	local effects = assets:FindFirstChild("Effects")
	return effects and effects:FindFirstChild("DeathEffects")
end

local function exists(tab: string, itemName: string): boolean
	local items = itemsFor(tab)
	local item = items and items:FindFirstChild(itemName)
	if item == nil or item.Parent ~= items then return false end
	return item:IsA(if tab == "Revolvers" then "Model" elseif tab == "Characters" then "Configuration" else "ModuleScript")
end

-- An item by its name, or nil.
function LoadoutService.item(tab: string, itemName: any): Instance?
	local items = itemsFor(tab)
	return if type(itemName) == "string" and items and exists(tab, itemName) then items:FindFirstChild(itemName) else nil
end

-- Rarity Secret: only its owners and the game's owner have it, and only they see it.
local function secret(tab: string, itemName: string): boolean
	local item = LoadoutService.item(tab, itemName)
	return item ~= nil and item:GetAttribute("Rarity") == "Secret"
end

-- Whether an item has to be won or bought. One that can't be had anywhere is free, so nothing is ever out of reach.
local function forSale(tab: string, itemName: string): boolean
	if tab == "Characters" then return true end -- every outfit but the default one
	if LevelRewards.levelOf(tab, itemName) or secret(tab, itemName) then return true end
	if tab == "Eliminations" then return Shop.Deaths[itemName] ~= nil end
	for _, case in Cases.Cases do
		if table.find(case.Skins, itemName) then return true end
	end
	return false
end

-- Whether the player may equip this item. Every check of ownership goes through here.
function LoadoutService.owns(player: Player, tab: string, itemName: string): boolean
	local item = LoadoutService.item(tab, itemName)
	local onlyFor = item and item:GetAttribute("OnlyFor")
	if onlyFor ~= nil then return isAdmin(player) or table.find(string.split(tostring(onlyFor), ","), tostring(player.UserId)) ~= nil end
	if itemName == Data.DefaultEquipped[tab] or not forSale(tab, itemName) then return true end
	if (tab == "Revolvers" or secret(tab, itemName)) and isAdmin(player) then return true end -- the game's owner has every gun and Secret; nothing is saved for it
	local profile = PlayerDataService.get(player)
	local owned = profile and profile.data.owned
	return type(owned) == "table" and type(owned[tab]) == "table" and owned[tab][itemName] == true
end

-- The item the player (or bot, Shared/Participants) has equipped in a tab (always one that exists, else the default).
function LoadoutService.equipped(player: Instance, tab: string): string
	local name = player:GetAttribute("Equipped" .. tab)
	if type(name) == "string" and exists(tab, name) then
		return name
	end
	return Data.DefaultEquipped[tab]
end

local function apply(player: Player, equipped: { [string]: any })
	for _, tab in TABS do
		local name = equipped[tab]
		if type(name) ~= "string" or not exists(tab, name) or not LoadoutService.owns(player, tab, name) then
			name = Data.DefaultEquipped[tab]
			equipped[tab] = name
		end
		player:SetAttribute("Equipped" .. tab, name)
	end
end

-- Shows the player what they own, and takes off what they don't. Call it whenever data.owned changed.
function LoadoutService.refresh(player: Player)
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local spares = profile.data.spares or {}
	for _, tab in TABS do
		local items = itemsFor(tab)
		if items == nil then continue end
		for _, item in items:GetChildren() do
			Owned.set(player, tab, item.Name, LoadoutService.owns(player, tab, item.Name), if tab == "Revolvers" then spares[item.Name] else nil)
		end
	end
	player:SetAttribute("OwnedVersion", ((player:GetAttribute("OwnedVersion") or 0) :: number) + 1)
	if type(profile.data.equipped) ~= "table" then profile.data.equipped = {} end
	apply(player, profile.data.equipped)
end

-- Gives an item for good. Never yields.
function LoadoutService.unlock(player: Player, tab: string, itemName: string)
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local data = profile.data
	if type(data.owned) ~= "table" then data.owned = {} end
	if type(data.owned[tab]) ~= "table" then data.owned[tab] = {} end
	data.owned[tab][itemName] = true
	PlayerDataService.markDirty(player)
	LoadoutService.refresh(player)
end

local function onEquip(player: Player, tab: unknown, itemName: unknown)
	if type(tab) ~= "string" or not table.find(TABS, tab) then return end
	if type(itemName) ~= "string" or #itemName == 0 or #itemName > Data.MaxItemNameLength then return end
	local now = os.clock()
	if now - (lastRequestAt[player] or -math.huge) < Data.EquipCooldown then return end
	lastRequestAt[player] = now

	-- Until the saved choices have loaded, a change would be overwritten by them: refuse.
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	if not exists(tab, itemName) or not LoadoutService.owns(player, tab, itemName) then return end
	if profile.data.equipped[tab] == itemName then return end

	profile.data.equipped[tab] = itemName
	PlayerDataService.markDirty(player)
	player:SetAttribute("Equipped" .. tab, itemName)
end

function LoadoutService.start()
	for _, tab in TABS do
		if not exists(tab, Data.DefaultEquipped[tab]) then
			warn(`[LoadoutService] The default {tab} item "{Data.DefaultEquipped[tab]}" doesn't exist (Config/Data)`)
		end
	end

	local function onPlayerAdded(player: Player)
		for _, tab in TABS do
			if player:GetAttribute("Equipped" .. tab) == nil then
				player:SetAttribute("Equipped" .. tab, Data.DefaultEquipped[tab])
			end
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequestAt[player] = nil
	end)

	PlayerDataService.onLoaded(LoadoutService.refresh)
	Remotes.get("Equip").OnServerEvent:Connect(onEquip)
end

return LoadoutService
