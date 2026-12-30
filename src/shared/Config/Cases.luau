--!strict
-- Every case in the game (Server/Services/CaseService, Shared/CaseOdds). To add a case, add an entry to Cases.
-- A skin's rarity is the `Rarity` attribute on its model in Assets.Revolvers; it isn't repeated here.

return table.freeze({
	RequestCooldown = 0.5, -- seconds between one player's requests (server rate limit)
	BuyCooldown = 0.3, -- seconds between one player's purchases
	SellCooldown = 0.25, -- seconds between one player's sales of extra copies
	SellConfirm = 3, -- seconds the Sell button asks "Sure?"
	MaxIdLength = 50, -- longer case names and request IDs are refused
	History = 20, -- openings remembered per player, so a repeated request gets its old result back

	OpenCounts = table.freeze({ 1, 3, 5 }), -- how many owned cases can be opened at once
	GiveAmount = 5, -- of every case, for each press of the developers' Give button

	-- Stars paid for a duplicate. PLACEHOLDERS: not decided.
	DuplicateStars = table.freeze({ Common = 10, Rare = 25, Epic = 75, Legendary = 250, Mythic = 500 }) :: { [string]: number },

	-- Model: its look, in ReplicatedStorage.Assets.Cases (the menu's picture and colours are attributes on it).
	-- Odds: chance of each rarity. Any total works; a rarity without a skin left to win is skipped and the others
	--   share its part. Skins of the same rarity are equally likely.
	-- Duplicate: Stars for selling an extra copy, instead of DuplicateStars.
	-- Price: buys one case. Product: the developer product that charges the Robux price (0 = not made yet, see Shared/Products).
	-- PLACEHOLDERS: every name, odd and price. Contents: 20 guns each, every gun in one case only (adamtoal 2026-12-29).
	Cases = table.freeze({
		Outlaw = table.freeze({
			DisplayName = "Outlaw", Order = 1, Model = "Outlaw",
			Odds = table.freeze({ Common = 60, Rare = 27, Epic = 10, Legendary = 3 }) :: { [string]: number },
			Skins = table.freeze({ "Longhorn", "Prospector", "TinStar", "Barbwire", "Wanted", "Bandana", "Denim", "Lasso", "QueenBee", "Cowhide", "BankJob", "Jailbreak", "Banjo", "Windmill", "Sideshow", "Raccoon", "Stagecoach", "Vulture", "Twister", "Gatling" }),
			Price = table.freeze({ Stars = 1200, Robux = 75, Product = 3752483403 }),
		}),
		HighRoller = table.freeze({
			DisplayName = "High Roller", Order = 2, Model = "HighRoller",
			Odds = table.freeze({ Rare = 55, Epic = 30, Legendary = 15 }) :: { [string]: number },
			Skins = table.freeze({ "Overcharge", "BigMoney", "Tuxedo", "BigCat", "Pearls", "Vinyl", "Trophy", "Typewriter", "BoxOffice", "Ragtime", "Disco", "TopHat", "Jazz", "Chandelier", "ArtDeco", "Brilliant", "HighRoller", "Timekeeper", "CrownJewels", "Peacock" }),
			Price = table.freeze({ Stars = 2500, Robux = 149, Product = 3752483565 }),
		}),
		Hellfire = table.freeze({
			DisplayName = "Hellfire", Order = 3, Model = "Hellfire",
			Odds = table.freeze({ Rare = 60, Epic = 30, Legendary = 9, Mythic = 1 }) :: { [string]: number },
			Skins = table.freeze({ "Hellmouth", "ShortFuse", "IronHorse", "Boneyard", "Cerberus", "Phoenix", "Eruption", "LilDevil", "JackOLantern", "EvilEye", "Forge", "HotSauce", "Smokehouse", "HotRod", "Reaper", "Gargoyle", "WitchsBrew", "Matchstick", "Campfire", "FireEngine" }),
			Price = table.freeze({ Stars = 4000, Robux = 249, Product = 3752483570 }),
		}),
		Frostbite = table.freeze({
			DisplayName = "Frostbite", Order = 4, Model = "Frostbite",
			Odds = table.freeze({ Rare = 55, Epic = 30, Legendary = 15 }) :: { [string]: number },
			Skins = table.freeze({ "ColdSnap", "SnowGlobe", "Timberwolf", "Snowman", "IceFisher", "Gingerbread", "Icebreaker", "Mammoth", "Yeti", "ThinIce", "Frostfire", "Knitwear", "Waddle", "IceCastle", "Narwhal", "Nutcracker", "JackFrost", "SleighRide", "HotCocoa", "FairyLights" }),
			Price = table.freeze({ Stars = 2500, Robux = 149, Product = 3752483569 }),
		}),
		Mirage = table.freeze({
			DisplayName = "Mirage", Order = 5, Model = "Mirage",
			Odds = table.freeze({ Rare = 60, Epic = 30, Legendary = 9, Mythic = 1 }) :: { [string]: number },
			Skins = table.freeze({ "PricklyPear", "Oasis", "Dunes", "MagicCarpet", "Mosaic", "Caravan", "Fossil", "Hourglass", "Fennec", "Singularity", "Genie", "Scorpion", "Scarab", "Chameleon", "Kaleidoscope", "Stargazer", "Sidewinder", "Pharaoh", "Sandworm", "HighNoon" }),
			Price = table.freeze({ Stars = 4000, Robux = 249, Product = 3752483575 }),
		}),
		Mythic = table.freeze({ -- only Mythics, each 1 in 20 (adamtoal 2026-12-29)
			DisplayName = "Mythic", Order = 0, Model = "Mythic", Duplicate = 2000,
			Odds = table.freeze({ Mythic = 100 }) :: { [string]: number },
			Skins = table.freeze({ "Supernova", "Meltdown", "Prism", "Stormcaller", "Toxic", "Glitch", "Blackout", "Whiteout", "Leviathan", "Wyrm", "Aurora", "Quicksilver", "Phantom", "Sundown", "Toon", "Blossom", "Koi", "Porcelain", "Morpho", "Cathedral" }),
			Price = table.freeze({ Stars = 15000, Robux = 499, Product = 3754884689 }),
		}),
	}) :: { [string]: { DisplayName: string, Order: number, Model: string, Odds: { [string]: number }, Skins: { string }, Duplicate: number?, Price: { Stars: number, Robux: number, Product: number } } },
})
