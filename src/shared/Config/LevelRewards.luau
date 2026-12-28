--!strict
-- What each level gives (server: RewardService; screen: LevelRewardsController). Approved by adamtoal 2026-12-28; the Star and case amounts are placeholders.
-- Items can only be had by leveling up: never sell them or put them in a case. An item whose model doesn't exist yet is simply not shown.

return table.freeze({
	LastLevel = 50, -- nothing is given after it

	-- Tab and Item as in the Loadout: a model in Assets.Revolvers, a Configuration in Assets.Outfits or a module in Effects.DeathEffects.
	Items = table.freeze({
		table.freeze({ Level = 3, Tab = "Revolvers", Item = "Greenhorn" }),
		table.freeze({ Level = 8, Tab = "Eliminations", Item = "SmokingBoots" }),
		table.freeze({ Level = 10, Tab = "Characters", Item = "RanchHand" }),
		table.freeze({ Level = 15, Tab = "Revolvers", Item = "Lamplighter" }),
		table.freeze({ Level = 20, Tab = "Eliminations", Item = "Tumbleweed" }),
		table.freeze({ Level = 25, Tab = "Revolvers", Item = "Riverboat" }),
		table.freeze({ Level = 30, Tab = "Characters", Item = "Trapper" }),
		table.freeze({ Level = 40, Tab = "Eliminations", Item = "DustDevil" }),
		table.freeze({ Level = 50, Tab = "Revolvers", Item = "ElDorado" }),
		table.freeze({ Level = 50, Tab = "Characters", Item = "GrandMarshal" }),
	}),

	-- Every other level: a case on these, Stars on the rest.
	Case = "Outlaw",
	CaseLevels = table.freeze({ 5, 12, 18, 23, 28, 33, 38, 43, 47 }),
	FirstStars = 100, -- grows by MoreStars every StarsEvery levels
	MoreStars = 50,
	StarsEvery = 4,
})
