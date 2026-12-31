--!strict
-- What the shop sells besides single cases (a case's own price is in Config/Cases). The cards are hand-built in StarterGui.Shop;
-- a card's name is its id here. PLACEHOLDERS: every price.
-- Product: the developer product that charges the Robux price (0 = not made yet, see Shared/Products). Its price is set on Roblox: keep both the same.

return table.freeze({
	AnswerWait = 5, -- seconds to wait for a purchase
	BuyCooldown = 0.5, -- seconds between one player's requests (server rate limit)
	ReceiptHistory = 200, -- Robux purchases remembered per player, so none is given twice
	PolicyAttempts = 5, -- tries to ask Roblox whether a player may buy cases with Robux

	-- No longer sold (user, 2026-12-30). They stay here so that one that was already paid for is still given.
	Bundles = table.freeze({
		DevilsDeal = table.freeze({ Case = "Hellfire", Count = 5, Robux = 999, Product = 3752483659 }),
		FrontierPack = table.freeze({ Case = "Outlaw", Count = 5, Robux = 329, Product = 3752483580 }),
	}) :: { [string]: { Case: string, Count: number, Robux: number, Product: number } },

	-- No longer sold either (user, 2026-12-30); kept for the same reason. Whoever bought it keeps all of it. Gives: { Loadout tab, name }.
	Packs = table.freeze({
		PortalPack = table.freeze({ Gives = table.freeze({ { "Revolvers", "Portal" }, { "Eliminations", "Portal" } }), Robux = 799, Product = 3754965865 }),
	}) :: { [string]: { Gives: { { string } }, Robux: number, Product: number } },

	-- Bought once and owned for good. Pass: the gamepass on Roblox, with the price on it. What VIP does: Shared/Vip.
	Passes = table.freeze({
		VIP = table.freeze({ Robux = 49, Pass = 2135605374 }),
	}) :: { [string]: { Robux: number, Pass: number } },

	-- Stars for Robux. A case is about 16 Stars per Robux (Config/Cases): the smallest pack gives that too, a bigger one more (up to 20).
	-- When a case's price changes, keep it so: neither way may be a bad deal (Mythic costs more Stars on purpose). The products' names on Roblox hold no amounts.
	Stars = table.freeze({
		Handful = table.freeze({ Stars = 1300, Robux = 79, Product = 3754668087 }),
		Sack = table.freeze({ Stars = 3200, Robux = 179, Product = 3754668246 }),
		Strongbox = table.freeze({ Stars = 6500, Robux = 349, Product = 3754668275 }),
		Vault = table.freeze({ Stars = 14000, Robux = 699, Product = 3754668303 }),
	}) :: { [string]: { Stars: number, Robux: number, Product: number } },

	-- Names of modules in Assets.Effects.DeathEffects. Each has one price: Robux or Stars.
	Deaths = table.freeze({
		Undertaker = table.freeze({ Robux = 399, Product = 3752483664 }),
		Timber = table.freeze({ Stars = 3000 }),
		Spinout = table.freeze({ Stars = 1500 }),
		Blowback = table.freeze({ Stars = 1500 }),
	}) :: { [string]: { Robux: number?, Stars: number?, Product: number? } },

	-- Names in Assets.Outfits, each in both team colours. The simpler ones cost Stars, the more detailed ones Robux (decided 2026-12-28; the amounts are placeholders).
	Outfits = table.freeze({
		BoneRider = table.freeze({ Robux = 499, Product = 3754238100 }),
		StarRider = table.freeze({ Robux = 499, Product = 3754238105 }),
		Vaquero = table.freeze({ Robux = 349, Product = 3754238095 }),
		RodeoStar = table.freeze({ Robux = 349, Product = 3754238097 }),
		Bandit = table.freeze({ Stars = 4000 }),
		BountyHunter = table.freeze({ Stars = 4000 }),
		Engineer = table.freeze({ Stars = 2500 }),
		Prospector = table.freeze({ Stars = 2500 }),
	}) :: { [string]: { Robux: number?, Stars: number?, Product: number? } },
})
