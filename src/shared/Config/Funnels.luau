--!strict
-- What Roblox's Funnels page shows (Server/Services/FunnelService). Steps are told apart by their number: put a new one at the end,
-- and never give a number another meaning. At most 10 funnels for the whole game, the first one included.

return table.freeze({
	-- Once per player ever. Each step only counts after the one before it.
	NewPlayer = table.freeze({
		"Joined", -- everyone, also a phone that still has to go to its own server
		"In the saloon", -- the first loading screen is gone
		"First match",
		"First shot",
		"First elimination",
		"Finished a match",
		"Second match",
		"Third match",
	}),
	FirstMatchDone = 6, -- until this step a match counts as one of a new player

	-- Every match someone is in.
	Match = table.freeze({ Name = "Match", Steps = table.freeze({ "Started", "Finished" }) }),
	KillsEvent = "Kills in a match", -- custom event, its value is the number

	-- Every time someone opens the shop. Only what costs Robux.
	Shop = table.freeze({ Name = "Shop (Robux)", Steps = table.freeze({ "Opened the shop", "Saw the Robux price window", "Paid" }) }),
	ShopCooldown = 5, -- seconds: opening it again sooner is the same visit
})
