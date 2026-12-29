--!strict
-- Who the bots are and what they say (Server/Bots/Identity and Chat).

return table.freeze({
	-- Made up; none was a Roblox account when checked (2026-12-26). Check new ones the same way (users.roblox.com, usernames).
	Names = table.freeze({ -- no two alike, so a match never has two "beetles"
		"HazyMango17", "xBeetle908x", "itspuffin537", "ravenhazy03", "turbo_lynx220", "itscomet29", "JollyNoodle12",
		"maplecloudy37", "pandasalty23", "xWillow04x", "wobblyotter36", "CloudyWalnut02", "rustyacorn445", "biscuitminty60",
		"badger88ss", "xWaffle04x", "BreezyKoala54", "ember627ss", "crispy_pickle622", "mellowradish08", "minty_falcon37",
		"nifty_tofu672", "xMarlin820x", "nifty_pebble55", "BouncyCactus29",
	}),
	LevelNear = table.freeze({ -4, 6 }), -- the level shown next to a bot, compared to the average of the players here

	-- Chance of each kind of gun skin, by the skin's Rarity; the rest play with the Classic. Never above Rare: those stay special.
	Skins = table.freeze({ Common = 0.35, Rare = 0.2 }) :: { [string]: number },
	Deaths = table.freeze({ Spinout = 0.08, Blowback = 0.08 }) :: { [string]: number }, -- the rest: the free one

	-- What their profile says, made up from their level: part of its XP that came from kills, wins per match, and the best streak (this times the square root of the level, more or less).
	KillShare = 0.6,
	WinRate = table.freeze({ 0.25, 0.5 }),
	Streak = 3,

	LeaveChance = 0.12, -- of each bot leaving after a match; another one takes its place

	-- Chat: only these lines, when something happens. Never answers anyone and never says what it is.
	Chat = true,
	ChatGap = 14, -- seconds between any two lines from bots
	ChatOwnGap = 60, -- and from the same bot
	ChatNoRepeat = 8, -- a line isn't used again until this many others were
	Typing = table.freeze({ 1.2, 3.5 }), -- seconds from what happened to the line
	StreakFrom = 4, -- kills in a row worth a line
	Lines = table.freeze({
		Start = table.freeze({ Chance = 0.12, Text = table.freeze({ "gl", "good luck all", "glhf", "lets do this", "here we go" }) }),
		WonAlone = table.freeze({ Chance = 0.6, Text = table.freeze({ "gg", "good game", "gg all", "good round", "lets go" }) }), -- Free-for-All
		Won = table.freeze({ Chance = 0.2, Text = table.freeze({ "gg", "good game", "nice one team", "gg all", "good round", "we got it" }) }),
		Lost = table.freeze({ Chance = 0.2, Text = table.freeze({ "gg", "close one", "next round", "so close", "wp", "good game" }) }),
		Streak = table.freeze({ Chance = 0.3, Text = table.freeze({ "lets go", "on a roll", "yesss", "cant miss", "too good" }) }),
		Died = table.freeze({ Chance = 0.03, Text = table.freeze({ "nice shot", "ns", "good shot", "oof", "didnt see that", "wow ok" }) }),
	}) :: { [string]: { Chance: number, Text: { string } } },
})
