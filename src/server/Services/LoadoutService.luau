--!strict
-- What each player has equipped: their revolver skin and their elimination (the death their victims play).
--   The Loadout menu (adamtoal's LoadoutController) sends Equip(tab, itemName):
--     tab "Revolvers": itemName is a model in ReplicatedStorage.Assets.Revolvers
--     tab "Eliminations": itemName is a module in ReplicatedStorage.Assets.Effects.DeathEffects
--   Accepted choices go into the player attributes EquippedRevolvers and EquippedEliminations (the menu
--   shows whatever these say, so a refused request gets no reply) and are saved (PlayerDataService).
--   RevolverService gives the equipped skin at each spawn, so a change during a match shows on the next
--   spawn. ShotService sends the killer's elimination with Eliminated.
-- Attributes are set to the defaults on join, then to the saved choices once they've loaded; a saved item
-- that no longer exists is replaced by the default.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = require(Shared:WaitForChild("Config"):WaitForChild("Data") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

local TABS = { "Revolvers", "Eliminations" }

local LoadoutService = {}

local lastRequestAt: { [Player]: number } = {} -- plain table, cleared on leave

-- The folder whose children are the items of a tab.
local function itemsFor(tab: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if assets == nil then return nil end
	if tab == "Revolvers" then
		return assets:FindFirstChild("Revolvers")
	end
	local effects = assets:FindFirstChild("Effects")
	return effects and effects:FindFirstChild("DeathEffects")
end

local function exists(tab: string, itemName: string): boolean
	local items = itemsFor(tab)
	local item = items and items:FindFirstChild(itemName)
	if item == nil or item.Parent ~= items then return false end
	return if tab == "Revolvers" then item:IsA("Model") else item:IsA("ModuleScript")
end

-- Whether the player may equip this item. Every check of ownership goes through here.
-- shortcut: everything is allowed until adamtoal decides what's free and what's paid (docs/HANDOFF.md).
function LoadoutService.owns(_player: Player, _tab: string, _itemName: string): boolean
	return true
end

-- The item the player has equipped in a tab (always one that exists, else the default).
function LoadoutService.equipped(player: Player, tab: string): string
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

	PlayerDataService.onLoaded(function(player, profile)
		if type(profile.data.equipped) ~= "table" then
			profile.data.equipped = {}
		end
		apply(player, profile.data.equipped)
	end)
	Remotes.get("Equip").OnServerEvent:Connect(onEquip)
end

return LoadoutService
