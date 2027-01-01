--!strict
-- What the menus sound like (Client/Ui/UiSounds). Every sound was picked by the user by ear (2026-12-29), at the "Quiet" loudness.
-- The ones heard all the time have several recordings of the same kind, so they don't get annoying: never the same one twice in a
-- row, and each a little higher or lower. All real recordings (Pro Sound Effects; the tunes are KPM's Western Stings), licensed on Roblox.

type Layer = { Id: number, From: number, To: number, Peak: number, Share: number, Wait: number, Speed: number }
export type Take = { Layer }
export type Sound = { Loud: number, Vary: number, Gap: number, Takes: { Take } }

-- From, To: the part that is played. Peak: how loud the recording is, measured, so all come out alike. Share: of the sound's Loud.
local function layer(id: number, from: number, to: number, peak: number, share: number?, wait: number?, speed: number?): Layer
	return { Id = id, From = from, To = to, Peak = peak, Share = share or 1, Wait = wait or 0, Speed = speed or 1 }
end
local function pluck(wait: number, speed: number, share: number): Layer -- a muted violin string
	return layer(9126162417, 0, 0.8, 0.302, share, wait, speed)
end
local function one(...: any): { Take } return { { layer(...) } } end

return table.freeze({
	-- Vary: how much higher or lower at most. Gap: seconds before the same sound may come again.
	Sounds = {
		Hover = { Loud = 0.018, Vary = 0.08, Gap = 0.05, Takes = { -- tiny clicks of a rotary switch
			{ layer(9126029394, 0.03, 0.2, 0.374) },
			{ layer(9126029146, 0.03, 0.2, 0.345) },
			{ layer(9126028875, 0.09, 0.26, 0.259) },
			{ layer(9126029019, 0.03, 0.2, 0.318) },
			{ layer(9126028805, 0.21, 0.38, 0.331) },
			{ layer(9126029067, 0.21, 0.38, 0.338) },
			{ layer(9126028876, 0.33, 0.5, 0.404) },
			{ layer(9126029159, 0.24, 0.41, 0.243) },
			{ layer(9126029285, 0.24, 0.41, 0.301) },
		} },
		Click = { Loud = 0.045, Vary = 0.06, Gap = 0.03, Takes = { -- a wood block
			{ layer(9120917604, 0, 0.3, 0.292, 1, 0, 0.9) },
			{ layer(9120917605, 0, 0.3, 0.303, 1, 0, 0.9) },
			{ layer(9120917609, 0, 0.3, 0.283, 1, 0, 0.9) },
			{ layer(9120917438, 0, 0.3, 0.275, 1, 0, 0.9) },
			{ layer(9120917813, 0, 0.3, 0.308, 1, 0, 0.9) },
			{ layer(9120917978, 0, 0.3, 0.278, 1, 0, 0.9) },
			{ layer(9120917794, 0, 0.3, 0.287, 1, 0, 0.9) },
		} },
		Close = { Loud = 0.045, Vary = 0.06, Gap = 0.1, Takes = { -- a wooden sign on a shop door is turned around
			{ layer(9126280354, 0, 0.45, 0.819) },
			{ layer(9126280360, 0.1, 0.55, 0.822) },
			{ layer(9126280358, 0.35, 0.75, 0.722) },
		} },
		Equip = { Loud = 0.072, Vary = 0.05, Gap = 0.1, Takes = one(9113104176, 0, 0.55, 0.824) }, -- a gun is cocked

		-- a menu opens
		Loadout = { Loud = 0.066, Vary = 0.05, Gap = 0.3, Takes = one(9114701864, 0, 0.75, 0.782) }, -- a gun leaves its holster
		Cases = { Loud = 0.066, Vary = 0.05, Gap = 0.3, Takes = one(9116323566, 0.42, 1.05, 0.361) }, -- a key in a lock
		Shop = { Loud = 0.042, Vary = 0.03, Gap = 0.3, Takes = one(9125935023, 0, 1.6, 0.686) }, -- the bell on a shop's door
		Rewards = { Loud = 0.066, Vary = 0.05, Gap = 0.3, Takes = one(9116248999, 0, 1, 0.286) }, -- a leather book
		Settings = { Loud = 0.054, Vary = 0.05, Gap = 0.3, Takes = one(9120490110, 0, 0.35, 0.483) }, -- a wall switch
		Profile = { Loud = 0.066, Vary = 0.05, Gap = 0.3, Takes = one(9117309702, 0, 0.6, 0.184) }, -- a photograph is picked up
		Trade = { Loud = 0.066, Vary = 0.05, Gap = 0.3, Takes = one(9119670016, 0, 0.55, 0.608) }, -- a suitcase is put down
		Mastery = { Loud = 0.066, Vary = 0.05, Gap = 0.3, Takes = one(9112909615, 0, 0.6, 0.444) }, -- a shotgun is pumped
		Challenges = { Loud = 0.066, Vary = 0.05, Gap = 0.3, Takes = { -- a sheet of paper is turned
			{ layer(9125722099, 0.17, 0.65, 0.33) },
			{ layer(9125723307, 0.22, 0.6, 0.454) },
			{ layer(9125723208, 0.4, 0.75, 0.319) },
			{ layer(9125723592, 0.4, 0.85, 0.209) },
		} },

		-- moments
		Buy = { Loud = 0.084, Vary = 0, Gap = 1, Takes = { { -- a cash drawer, and two notes going up
			layer(9119717523, 0, 0.23, 0.816, 0.7), layer(9114061298, 0.68, 1.1, 1, 1, 0.08), pluck(0.3, 1, 0.5), pluck(0.4, 1.335, 0.55),
		} } },
		Reward = { Loud = 0.072, Vary = 0, Gap = 0.5, Takes = { { pluck(0, 1, 0.8), pluck(0.1, 1.26, 0.9), pluck(0.2, 1.5, 1), pluck(0.34, 2, 1) } } },
		TradeAsk = { Loud = 0.066, Vary = 0.05, Gap = 0.3, Takes = one(9120918497, 0.36, 1.05, 0.629) }, -- someone wants to trade: a knock on a door
		PartyNews = { Loud = 0.066, Vary = 0, Gap = 0.3, Takes = { { pluck(0, 1, 0.8), pluck(0.1, 1.335, 1) } } }, -- something happened in the party
		-- The sign that says a match has started: it lands with a knock on wood, and only then a wooden train whistle goes toot-toot.
		MatchStarted = { Loud = 0.07, Vary = 0, Gap = 1, Takes = { {
			layer(9120937608, 0, 0.35, 1, 0.5, 0.2), layer(9120223157, 0.25, 0.7, 0.443, 0.86, 0.68), layer(9120223157, 0.25, 0.8, 0.443, 1, 1.01),
		} } },
		-- Play in the saloon and Join on that sign: the plucked string goes up, with a desk bell on top. No click on wood under it.
		Join = { Loud = 0.06, Vary = 0, Gap = 0.3, Takes = { {
			pluck(0, 1, 0.83), pluck(0.1, 1.5, 1), layer(9125485591, 0.2, 1.4, 0.727, 0.75, 0.1, 0.5),
		} } },
		TooFew = { Loud = 0.054, Vary = 0.04, Gap = 0.2, Takes = { { -- two dull knocks
			layer(9120793505, 0.14, 0.5, 0.776, 1, 0, 0.85), layer(9120793505, 0.14, 0.5, 0.776, 0.8, 0.13, 0.75),
		} } },

		-- The killstreak poster: paper slides in, then an office stamp as the medal lands (Config/StreakPoster.Stamp).
		Streak = { Loud = 0.099, Vary = 0.03, Gap = 0, Takes = { { layer(9125723208, 0.4, 0.8, 0.319, 0.7), layer(9114026047, 0, 0.5, 0.252, 1, 0.56, 0.95) } } },

		-- The winner screen: short western tunes, over before it closes. The long Gap: it opens again after a look in the Loadout.
		RoundWin = { Loud = 0.085, Vary = 0, Gap = 20, Takes = one(1842190166, 1.4, 8, 0.86) },
		RoundLoss = { Loud = 0.085, Vary = 0, Gap = 20, Takes = one(1842188456, 0, 6.5, 0.879) },
		RoundDraw = { Loud = 0.085, Vary = 0, Gap = 20, Takes = one(1842188393, 0, 6.5, 0.806) },
		-- What the match paid, counting up under the board (Ui/RoundRewards).
		XP = { Loud = 0.03, Vary = 0, Gap = 0.1, Takes = one(9117848644, 0.08, 0.35, 0.681) }, -- a soft pop for each line
		Boom = { Loud = 0.024, Vary = 0, Gap = 1, Takes = one(9116973348, 0, 1.15, 0.283) }, -- the dynamite in the saloon blows up: a mortar's round thump; picked 2026-12-31
		LevelUp = { Loud = 0.06, Vary = 0, Gap = 0.5, Takes = { { -- the plucked string runs up and ends on a chord
			pluck(0, 1, 0.7), pluck(0.08, 1.26, 0.75), pluck(0.16, 1.5, 0.85), pluck(0.26, 2, 1), pluck(0.26, 1.5, 0.6), pluck(0.26, 1.26, 0.6),
		} } },
	} :: { [string]: Sound },
	XPSteps = { 1, 1.125, 1.25, 1.5, 1.667 }, -- the pop goes up with every line

	-- The fuse at the bottom of a menu when a match is about to start (MatchFuseController) and of the dynamite in the saloon; picked by ear 2026-12-30. A sizzle that
	-- gets louder at the end, and a short fizz. No notes and no low part (Low, Mid: dB), so it stays out of the saloon music's way.
	Fuse = {
		Low = -30,
		Mid = -6,
		Music = 0.55, -- how loud the music is meanwhile
		MusicDown = 0.6, -- seconds
		MusicUp = 1,
		MusicStay = 2.2, -- how long it stays that quiet after the countdown: the sign's whistle
		FadeOut = 0.3, -- the menu is closed
		-- At: seconds after the fuse is lit. From, Long: the part of the recording. Loud to LoudEnd. In, Out: fades.
		Parts = {
			{ Id = 9114447277, Peak = 0.368, At = 0, From = 0.45, Long = 3, Loud = 0.045, LoudEnd = 0.045, In = 0.03, Out = 0.4 },
			{ Id = 9114447275, Peak = 0.414, At = 2.6, From = 1.3, Long = 3.8, Loud = 0.024, LoudEnd = 0.024, In = 0.4, Out = 0.4 },
			{ Id = 9114447277, Peak = 0.368, At = 6, From = 2.2, Long = 2.9, Loud = 0.03, LoudEnd = 0.045, In = 0.4, Out = 0.4 },
			{ Id = 9114447275, Peak = 0.414, At = 8.5, From = 2.7, Long = 1.6, Loud = 0.045, LoudEnd = 0.07, In = 0.4, Out = 0.15 },
			{ Id = 9119166424, Peak = 0.793, At = 9.9, From = 0.05, Long = 1, Loud = 0.06, LoudEnd = 0.06, In = 0.01, Out = 0.5 },
		},
	},

	-- The InputContext that is on while a menu is open, and its sound. LevelRewardsMenu is also Challenges.
	Menus = {
		LoadoutMenu = "Loadout", CaseMenu = "Cases", ShopMenu = "Shop", SettingsMenu = "Settings", LevelRewardsMenu = "Rewards",
		ProfileMenu = "Profile", TradeMenu = "Trade", PartyMenu = "Profile", GiftMenu = "Profile", GunMasteryMenu = "Mastery",
	} :: { [string]: string },

	-- Buttons by name. None: something to drag, what is behind a window, or the touch controls. A button with the attribute OwnSound makes its own click.
	None = { Shade = true, Dim = true, Drag = true, Hit = true, Track = true, Shoot = true, Roll = true, JumpButton = true } :: { [string]: boolean },
	Closes = { Close = true, Back = true, Later = true, Cancel = true, Decline = true, Done = true } :: { [string]: boolean },
	CloseWait = 0.3, -- seconds after a click in which a closing menu needs no sound of its own
})
