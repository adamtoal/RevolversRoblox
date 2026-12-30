--!strict
-- Where something the player doesn't own can be had: the words on the Loadout's button, and the place it leads to (HudController).
-- Everything has one source: a level, a pack, the shop or a case (Config/LevelRewards, Shop, Cases).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cases = require(Shared:WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any
local LevelRewards = require(Shared:WaitForChild("LevelRewards") :: ModuleScript)
local Products = require(Shared:WaitForChild("Products") :: ModuleScript) :: any
local RobuxPrice = require(script.Parent:WaitForChild("RobuxPrice") :: ModuleScript) :: any

-- id: the case, or the shop's card. note: one line for the player. icon: a picture for the button.
export type Source = { place: "Level" | "Shop" | "Case", id: string, section: string?, label: string, note: string, icon: string, level: number? }

-- The picture of a button in the lobby's bar.
local function barIcon(name: string): string
	return (Players.LocalPlayer :: any).PlayerGui.Hud.Root.Bar[name].Icon.Image
end

return function(tab: string, itemName: string): Source?
	local level = LevelRewards.levelOf(tab, itemName)
	if level then return { place = "Level", id = itemName, label = "Level Rewards", note = `Reach level {level} to get it for free`, icon = barIcon("Rewards"), level = level } end

	local pack = Products.packWith(tab, itemName)
	if pack then
		local card = (Players.LocalPlayer :: any).PlayerGui.Shop.Menu.Page.List[pack]
		return { place = "Shop", id = pack, section = "Bundles", label = "View in Shop", note = `Part of the {card:GetAttribute("DisplayName")}`, icon = barIcon("Shop") }
	end

	local item = Products.items[itemName]
	if item and item.tab == tab then
		local price = if item.stars then `{(tostring(item.stars):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))} Stars` else RobuxPrice.text(itemName)
		return { place = "Shop", id = itemName, section = if tab == "Characters" then "Outfits" else "Deaths", label = "View in Shop", note = `In the shop for {price}`, icon = barIcon("Shop") }
	end

	for caseId, case in if tab == "Revolvers" then Cases.Cases else {} do
		if table.find(case.Skins, itemName) then
			return { place = "Case", id = caseId, label = "Open Cases", note = `Drops from the {case.DisplayName} Case`, icon = (ReplicatedStorage :: any).Assets.Cases[case.Model]:GetAttribute("Icon") }
		end
	end
	return nil
end
