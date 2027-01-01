--!strict
-- How the menus move (Client/Ui/Juice). Picked by the user from 30 concepts (2026-12-29). Where several were liked they take turns
-- at random, never the same one twice in a row. Sizes are pixels on a screen 900 high, angles are degrees, times are seconds.

return table.freeze({
	-- Every button with a Top (Ui/ButtonFx). Hover, Press: how far it moves down, of its height. Squash: how flat it gets.
	-- Stiff, Damp: the spring. Little Damp wobbles longer.
	Buttons = {
		Jelly = { Hover = -0.03, Press = 0.04, Squash = 0.16, Stiff = 620, Damp = 13 },
		Heavy = { Hover = -0.08, Press = 0.1, Squash = 0.06, Stiff = 1300, Damp = 38 }, -- and dust
		Spark = { Hover = -0.03, Press = 0.07, Squash = 0.08, Stiff = 900, Damp = 26 }, -- a light runs over it, and stars
	} :: { [string]: { Hover: number, Press: number, Squash: number, Stiff: number, Damp: number } },
	Kick = 14, -- how hard a click hits the spring
	ShadePressed = 0.82, -- transparency of a pressed button's shade
	SweepTime = 0.45,

	-- Buttons without a Top (tabs, switches, cards) give way a little, in these screens. Not wider than FlatWidest.
	Flat = { Loadout = true, Cases = true, LevelRewards = true, GunMastery = true, Settings = true, MapVote = true } :: { [string]: boolean },
	FlatTime = 0.3,
	FlatSquash = 0.08,
	FlatWidest = 420,

	-- Menus by their InputContext. Move: what drops in. Cards: a list that can be dealt instead. The shop has its own.
	Menus = {
		LoadoutMenu = { Move = "Loadout.Menu.Canvas", Cards = "Row" },
		CaseMenu = { Move = "Cases.Browse.Canvas", Cards = "Left.List" },
		LevelRewardsMenu = { Move = "LevelRewards.Menu.Canvas", Cards = "Row" },
		GunMasteryMenu = { Move = "GunMastery.Canvas", Cards = "Guns.List" },
		SettingsMenu = { Move = "Settings.Root.Sign" },
		ProfileMenu = { Move = "Profile.Canvas.Board" },
		TradeMenu = { Move = "Trade.Canvas.Board" },
		PartyMenu = { Move = "Party.Canvas.Board" },
		GiftMenu = { Move = "Gift.Board" },
	} :: { [string]: { Move: string, Cards: string? } },
	DropTime = 0.62,
	DropRock = 1.6, -- boards that hold no list rock when they land
	DealRise = 60, -- how far the board comes up while its cards are dealt

	-- Cards one after another. Wait: between two of them, and all together never longer than Longest.
	Cards = {
		Deal = { Time = 0.34, Wait = 0.035 },
		Slide = { Time = 0.32, Wait = 0.018 },
		Pop = { Time = 0.34, Wait = 0.022 },
		Flip = { Time = 0.34, Wait = 0.025 },
	} :: { [string]: { Time: number, Wait: number } },
	Longest = 0.5,

	-- Picking a gun in the Loadout.
	PickTime = 0.5,
	Glow = { Common = 0.25, Rare = 0.4, Epic = 0.55, Legendary = 0.75, Mythic = 1, Secret = 1 } :: { [string]: number }, -- the rarer, the brighter

	-- Something was bought (Ui/BuyMoment).
	RobuxLongest = 60, -- it waits for Roblox's purchase window to close, but not longer than this
	RobuxAfter = 0.3, -- and then a moment for that window to fade
	BuyShade = 0.62, -- how dark the shop gets behind it

	-- Stars that come in (Ui/StarsMoment). Under BigFrom they always fly one by one.
	BigFrom = 100,
	CoinsFrom = 8,
	CoinsTo = 24,
	CoinWait = 0.035,
	CoinTime = 0.8,
	BigCount = 0.55, -- counting up
	BigStay = 0.45,

	-- Equipping in the Loadout: it flies into its category button.
	HolsterTime = 0.42,
	HolsterBack = 0.35, -- then it grows back on the left

	-- A new level: the bar shakes and bursts up into the badge.
	OverflowTime = 0.45,

	-- Text like metal (Ui/Metal): the menus' titles. true: with a light that runs over it. Names of items have their rarity's metal.
	MetalEvery = 5,
	MetalTime = 0.8,
	Metal = {
		["Loadout.Menu.Canvas.Title"] = true, ["Loadout.Menu.Canvas.Heading"] = false, ["Loadout.Menu.Canvas.Coins.Label"] = false,
		["Cases.Browse.Canvas.Title"] = true, ["Cases.Browse.Canvas.Left.Title"] = false, ["Cases.Browse.Canvas.Right.Title"] = false,
		["Cases.Browse.Canvas.ItemName"] = true, ["Cases.Reels.Canvas.Title"] = true,
		["Hud.Root.Money.Label"] = false, ["Hud.Root.Quests.Title"] = false, ["MapVote.Root.Sign.Board.Title"] = true,
		["Shop.Menu.Bar.Money.Label"] = false,
		["MatchStarted.Canvas.Swing.Board.Title"] = true,
		["Settings.Root.Sign.Board.Title"] = true, ["Settings.Root.Sign.Codes.Title"] = true,
		["LevelRewards.Menu.Canvas.Bar.Title"] = true, ["LevelRewards.Moment.Canvas.Title"] = true,
		["LevelRewards.Menu.Canvas.Challenges.Mastery.Title"] = false, ["LevelRewards.Menu.Canvas.Challenges.Quests.Title"] = false,
		["LevelRewards.Menu.Canvas.Challenges.Medals.Title"] = false, ["LevelRewards.Menu.Canvas.Challenges.Punch.Title"] = false,
		["GunMastery.Canvas.Bar.Title"] = true, ["GunMastery.Canvas.Guns.Title"] = false,
		["Trade.Canvas.Board.Title"] = true, ["Trade.Canvas.Board.StockTitle"] = false, ["Profile.Canvas.Board.GunsTitle"] = false,
		["WinnerScreen.Root.Board.Rewards.Stars"] = false,
	} :: { [string]: boolean },

	-- The lobby's big buttons float.
	Float = 3, -- up and down
	FloatSpeed = 1.6,
	FloatTurn = 0.3, -- never 0: what isn't turned at all jumps from pixel to pixel, which looks choppy when it is this slow
	GlintEvery = 7, -- a small glint walks along the row
	GlintStep = 0.14,
	GlintTime = 0.5,

	-- The shop's cards (ShopController; picked from a playable mockup, 2026-12-30). Pixels, seconds, parts of its size.
	ShopCards = {
		Grow = 0.04, GrowMost = 30, Stiff = 260, Damp = 20, -- the card under the mouse, on a spring
		Dim = 0.24, -- how dark the others get
		Room = 0.3, -- how much of the item's colour the room takes
		PerkGrow = 0.07, -- how much "2x Stars" and "2x XP" on the VIP card grow with it
		Kick = 2.2, KickFirst = 0.25, KickEvery = 1.1, -- its price buttons wobble
		ShineEvery = 4, ShineNext = 0.35, -- a light runs over the price buttons, from one to the next
		Hop = 16, HopTime = 0.45, -- the picture of the tab that was picked
		FlyTime = 0.55, FlyHigh = 60, FlyTurn = 7, FlySize = 1.38, -- a case on its way to the Cases menu; FlySize: as big as the 3D one there, times its window
	},

	-- The quests on the Challenges page, for who pressed Quests in the saloon (ChallengesPage.spot).
	Spot = {
		Pop = 0.45, -- the panel swells and settles
		Swell = 0.04,
		Dim = 0.5, -- how dark the other panels are at first
		Stay = 1.8, -- seconds they stay so
		Fade = 0.6,
		Speed = 3.2, -- the golden edge breathes as long as the page is open
		Deep = 0.45,
	},

	-- The fuse at the bottom of a menu when a match is about to start (MatchFuseController). It is as long as From.
	Fuse = {
		From = 10, -- seconds before the match
		Hurry = 3, -- the number turns red
		SlideTime = 0.3,
		SparkEvery = 0.09,
	},

	-- The countdown for who stands in the saloon (MatchDynamiteController). Its fuse burns as long as Fuse.From; Hurry is the same too.
	Dynamite = {
		Drop = 0.5, -- comes down from above
		Leave = 0.35,
		Above = 0.42, -- of the screen's height: how far away that is
		Small = 0.8, -- until the fuse is lit
		Grow = 0.55,
		Pop = 0.25, -- the number, every second
		PopAll = 0.07, -- the dynamite with it
		Shake = 2.2, -- pixels, during the last seconds
		Over = 1, -- how long it stays after it went off; the loading screen covers it after Match.StartHold
		Swell = 0.07, -- it goes white hot
		Blast = 0.75, -- the puffs of fire and the pieces
		Flash = 0.35,
		Voting = 0.78, -- size while the vote sign is up
		BounceSpeed = 13, -- when that sign goes: how fast it bounces, and how soon that is over
		BounceCalm = 5,
		Phone = 1.1, -- size on small screens
		PhoneY = 0.225,
	},

	-- The sign in the saloon with what was earned (LobbyRewardsController).
	LobbyRewards = {
		Wait = 0.5, -- after the saloon is on screen
		In = 0.4,
		Count = 0.6, -- the XP
		Pop = 0.38, -- a card
		Step = 0.15, -- from one card to the next
		Stay = 1.2, -- the sign is there for 3 to 4 seconds in all (user)
		FlyTime = 0.75,
		FlyHigh = 50,
		Leave = 0.15, -- after the last reward has left
		Out = 0.3,
		Most = 3, -- cards; more would be wider than the row of buttons
		BarTall = 137, -- the row of buttons on a screen 900 high: the sign is drawn for that
		Above = 8, -- between the two
	},

	-- The match in the Play button, for who is in the saloon while it runs (HudController).
	PlayMatch = {
		Late = 10, -- seconds left from which the time is gold and ticks
		LateColor = Color3.fromHex("ffd257"),
		Tick = 1.18, -- how big it gets every second
		TickTime = 0.3,
		Pulse = 1.8, -- the ring around the red dot
		Ring = 2.4,
		Alone = 1.5, -- seconds without enough players before it says so
	},

	-- The sign that says a match has started, for who was in a menu (MatchStartedController).
	Started = {
		In = 0.5, -- falls down
		Stay = 5, -- seconds in all; longer while the mouse is on it
		Out = 0.35,
		Swing = 5, -- degrees at first
		Speed = 6.5,
		Calm = 1.5, -- how fast the swinging stops
	},
})
