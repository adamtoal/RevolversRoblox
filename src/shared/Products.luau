--!strict
-- Everything the shop sells, from Config/Cases and Config/Shop, by id (a case's, bundle's, pack's, pass's, Star pack's, death's or outfit's name; they are all different).
-- product: the developer product that charges the Robux price; 0 until it exists (then Studio pretends to buy it: ShopService).

local Config = script.Parent:WaitForChild("Config")
local Cases = require(Config:WaitForChild("Cases") :: ModuleScript) :: any
local Shop = require(Config:WaitForChild("Shop") :: ModuleScript) :: any

export type Item = {
	id: string,
	kind: "Case" | "Bundle" | "Pack" | "Pass" | "Stars" | "Death" | "Outfit",
	tab: string?, -- where a Death or Outfit is in the Loadout: it is bought once and then owned
	case: string?, -- what a Case or Bundle gives
	gives: { { string } }?, -- what a Pack gives: { Loadout tab, name }, each owned for good
	count: number, -- how many of it; of a Star pack, the Stars
	robux: number?,
	stars: number?,
	product: number,
	pass: number?, -- the gamepass of a Pass; it has no product
}

local Products = {}
Products.items = {} :: { [string]: Item }
Products.byProduct = {} :: { [number]: Item }

local function add(item: Item)
	assert(Products.items[item.id] == nil, `Two things for sale are called "{item.id}"`)
	Products.items[item.id] = item
	if item.product ~= 0 then
		assert(Products.byProduct[item.product] == nil, `Two things for sale use product {item.product}`)
		Products.byProduct[item.product] = item
	end
end

for id, case in Cases.Cases do
	add({ id = id, kind = "Case", case = id, count = 1, robux = case.Price.Robux, stars = case.Price.Stars, product = case.Price.Product })
end
for id, bundle in Shop.Bundles do
	add({ id = id, kind = "Bundle", case = bundle.Case, count = bundle.Count, robux = bundle.Robux, product = bundle.Product })
end
for id, pack in Shop.Packs do
	add({ id = id, kind = "Pack", gives = pack.Gives, count = 1, robux = pack.Robux, product = pack.Product })
end
for id, pass in Shop.Passes do
	add({ id = id, kind = "Pass", count = 1, robux = pass.Robux, product = 0, pass = pass.Pass })
end
for id, pack in Shop.Stars do
	add({ id = id, kind = "Stars", count = pack.Stars, robux = pack.Robux, product = pack.Product })
end
for id, death in Shop.Deaths do
	add({ id = id, kind = "Death", tab = "Eliminations", count = 1, robux = death.Robux, stars = death.Stars, product = death.Product or 0 })
end
for id, outfit in Shop.Outfits do
	add({ id = id, kind = "Outfit", tab = "Characters", count = 1, robux = outfit.Robux, stars = outfit.Stars, product = outfit.Product or 0 })
end

-- The pack that holds an item, or nil.
function Products.packWith(tab: string, itemName: string): string?
	for id, pack in Shop.Packs do
		for _, gift in pack.Gives do if gift[1] == tab and gift[2] == itemName then return id end end
	end
	return nil
end

return Products
