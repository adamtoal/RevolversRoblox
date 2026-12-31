--!strict
-- The camera flight and the countdown before a match (MatchStartController), in seconds unless it says otherwise.
-- How long it all takes: Match.IntroTime. The last three seconds of that are 3, 2, 1.

return table.freeze({
	Glide = 2.8, -- over the map, with its name
	Dive = 1.4, -- down to you; it lands just after the 3
	-- Where the dive comes in from, seen from the normal view: right, up, back in studs. The first one with nothing in the way is used.
	Above = table.freeze({ Vector3.new(0, 24, -8), Vector3.new(0, 14, 4), Vector3.new(-10, 16, 0), Vector3.new(10, 16, 0), Vector3.new(0, 8, 8), Vector3.new(0, 45, 0) }),
	Checks = 24, -- rays along each of those
	Rush = 22, -- degrees the view widens halfway down, for speed
	RushPeak = 0.75, -- into the dive the whoosh is loudest: when the camera is fastest

	TitleIn = 0.5,
	TitleOut = 0.4,
	TitleSlide = 0.06, -- of the screen's width
	RulesAt = 0.3, -- the Bounty mode's sign comes, after the loading screen has opened
	RulesOut = 0.35, -- it goes just before the 3
	RulesPop = 0.12, -- how much smaller it starts

	Slam = 0.9, -- a number starts this much bigger
	SlamTime = 0.2,
	Out = 0.25,
	WordTime = 0.9, -- Draw!
	RingTime = 0.45,
	RingFrom = 0.08, -- of the screen's height
	RingTo = 0.4,

	-- Real recordings (Pro Sound Effects, Creator Store). From: where in it it starts; Hold: seconds at full volume; Fade: to silence after that.
	Sounds = table.freeze({
		Count = { Id = 9116357355, From = 0.09, Hold = 0.3, Fade = 0.2, Volume = 0.24, Speed = 1 }, -- 3, 2, 1: a gun bolt
		Draw = { Id = 9113804175, From = 0, Hold = 2, Fade = 1.2, Volume = 0.55, Speed = 0.75 }, -- a church bell
	}),
	-- Over the glide: the start of one of these, shuffled: all of them before any comes back (KPM's Western Stings, Creator Store).
	Tunes = table.freeze({
		{ Id = 1842188243, From = 0.15, Volume = 0.129 },
		{ Id = 1842188444, From = 0, Volume = 0.2 },
		{ Id = 1842190130, From = 0, Volume = 0.142 },
		{ Id = 1842190120, From = 0, Volume = 0.111 },
		{ Id = 1842188443, From = 0, Volume = 0.124 }, -- the suspense one
	}),
	TuneFade = 0.9, -- from the end of the glide: silent before the 3
	-- The dive's whoosh: one of these at random each time. Peak: where in the recording it is loudest.
	Whooshes = table.freeze({
		{ Id = 9113080773, Peak = 0.75, Volume = 0.37 }, -- a rush of air
		{ Id = 9125357316, Peak = 1.1, Volume = 0.45 }, -- deeper and softer
	}),
})
