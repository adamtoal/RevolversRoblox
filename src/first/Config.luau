--!strict
-- The loading screens (LoadingScreen). Not in Shared/Config: these have to be here before anything else of the game is.

return table.freeze({
	FadeIn = 0.1, -- seconds to cover the game
	GiveUp = 10, -- seconds; it opens anyway if the game never says it is ready
	GiveUpJoining = 40, -- the same, for the first one

	LogoWait = 6, -- seconds at most the first screen waits for the logo's own pictures: it appears whole or not at all
	SaloonWait = 25, -- seconds at most it stays, once you are in the saloon, for the models and pictures there. Only a first visit needs it

	LongestStep = 1 / 30, -- seconds the animation moves on in one frame at most: when the game freezes for a moment it waits, instead of jumping
	Settle = 0.35, -- seconds it waits at most, once ready, for such a freeze to be over before it opens
	SmoothFrame = 1 / 40, -- seconds; a longer frame counts as a freeze

	-- Waiting: the cylinder keeps turning, one hole for every BulletTime. Six bullets go in, a fast turn, they drop out, again.
	BulletTime = 0.17,
	SpinHoles = 5, -- how long the fast turn takes, in holes
	DropHoles = 1, -- and the dropping out. With the six bullets these have to make 6 or 12, so it starts again with the first hole on top

	-- Ready: the missing bullets go in at once, one last turn, it locks with a burst, and you go in through it.
	FillTime = 0.09, -- seconds for a missing bullet
	FillStep = 0.06, -- between two of them
	LastSpin = 0.6,
	BlurFrom = 420, -- degrees a second from where the bullets start to blur. More than 1,200 looks like flicker: the holes are all the same
	BlurFull = 850,
	Hold = 0.2, -- seconds from the burst to going in
	OpenTime = 0.38,
	OpenZoom = 6, -- times bigger at the end
	BurstTime = 0.42,

	-- Real recordings (Pro Sound Effects, Creator Store). From: where in it it starts; Hold: seconds at full volume; Fade: to silence after that.
	Sounds = table.freeze({
		Bullet = { Id = 9118146845, From = 0, Hold = 0.06, Fade = 0.06, Volume = 0.2, Speed = 1 }, -- a bullet goes in: a relay click
		Spin = { Id = 9118048125, From = 0, Hold = 0.45, Fade = 0.35, Volume = 0.12, Speed = 1.15 }, -- the fast turn, and the last one: a ratchet wrench
		Lock = { Id = 9116357355, From = 0.09, Hold = 0.3, Fade = 0.2, Volume = 0.24, Speed = 1 }, -- it locks with the burst: a gun bolt
		Open = { Id = 9113842150, From = 0.85, Hold = 0.35, Fade = 0.35, Volume = 0.5, Speed = 1 }, -- you go in through it: cloth
	}),

	FactColor = "ffd658",
	-- One is picked each time, never the same twice in a row. *Stars* round the words to colour. Keep them true.
	Facts = table.freeze({
		"Every gun shoots exactly the same. *Pick the one that looks best.*",
		"A kill resets your *shot*, *roll* and *double jump* right away.",
		"Miss a day on your *punch card*? Nothing is lost.",
		"Get *5 kills* without dying and you start to glow.",
		"The glow changes color at *5, 10, 15 and 20 kills* in a row.",
		"Get 25 kills with a gun and it earns its first *charm*.",
		"The *Kill Badge* charm counts every kill you got with that gun.",
		"Press *F* to show off your gun.",
		"Press *V* to switch to first person.",
		"A kill from 100 studs away earns the *Longshot* medal.",
		"Shoot someone out of the air for the *Skeet Shot* medal.",
		"Get a kill while rolling for the *Tumbleweed* medal.",
		"Take out whoever got you last. That's *Payback*.",
		"Free for All is a race to *30 kills*. The top 3 all get paid.",
		"Weekly bounties change every *Monday*.",
		"The *El Dorado* can't be bought. You earn it at level 50.",
		"You can't be hit for *2 seconds* after you respawn.",
		"The *death animation* you wear plays on everyone you take out.",
		"You can change your *roll key* in Settings.",
		"Hold *Tab* during a match to see the scoreboard.",
	}),
})
