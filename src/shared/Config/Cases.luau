--!strict
-- Every case in the game (Server/Services/CaseService, Shared/CaseOdds). To add a case, add an entry to Cases.
-- A skin's rarity is the `Rarity` attribute on its model in Assets.Revolvers; it isn't repeated here.

return table.freeze({
	RequestCooldown = 0.5, -- seconds between one player's requests (server rate limit)
	MaxIdLength = 50, -- longer case names and request IDs are refused
	History = 20, -- openings remembered per player, so a repeated request gets its old result back

	-- Stars paid for a duplicate. PLACEHOLDERS: not decided, and nothing is paid until Stars exist.
	DuplicateStars = table.freeze({ Common = 10, Rare = 25, Epic = 75, Legendary = 250 }) :: { [string]: number },

	Cases = table.freeze({
		Outlaw = table.freeze({
			DisplayName = "Outlaw Case", -- placeholder name
			Model = "Outlaw", -- in ReplicatedStorage.Assets.Cases
			-- Chance of each rarity. PLACEHOLDERS. Any total works; a rarity without a skin left to win is
			-- skipped and the others share its part. Skins of the same rarity are equally likely.
			Odds = table.freeze({ Common = 60, Rare = 27, Epic = 10, Legendary = 3 }) :: { [string]: number },
			Skins = table.freeze({ "Overcharge", "Singularity", "HighRoller" }),
		}),
	}) :: { [string]: { DisplayName: string, Model: string, Odds: { [string]: number }, Skins: { string } } },
})
