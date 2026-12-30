--!strict
-- Footsteps, jumps and rolls in a match (Client/Controllers/FootstepController). The maps are small, so only a few people are heard, and only close by.

return table.freeze({
	-- Short dirt crunches (Pro Sound Effects, licensed on Roblox). Peak = how loud the recording is, measured, so all steps come out alike.
	Clips = {
		{ Id = 9118685574, Peak = 0.163 },
		{ Id = 9118685996, Peak = 0.103 },
		{ Id = 9118686201, Peak = 0.088 },
		{ Id = 9118686408, Peak = 0.384 },
		{ Id = 9118686645, Peak = 0.255 },
		{ Id = 9118686853, Peak = 0.079 },
	},
	Length = 0.3, -- seconds of a recording that are played
	-- From, To: the part of the recording that is played.
	Moves = table.freeze({
		Jump = { Id = 9116253899, Peak = 0.044, From = 0.25, To = 0.75 }, -- a leather boot
		DoubleJump = { Id = 9119700676, Peak = 0.614, From = 0, To = 0.58 }, -- a light swish
		Roll = { Id = 9125380617, Peak = 0.067, From = 0.55, To = 1.4 }, -- a baseball player's slide in the dirt
	}),
	JumpSpeed = 25, -- studs/s upwards that count as a jump (one starts at Movement.JumpPower); ladders and stairs are slower
	Stride = 5, -- studs per step: the run animation takes two in 0.625 s at 16 studs/s

	-- Loudness, picked by the user by ear (2026-12-29).
	Own = 0.025,
	OwnMove = 0.05, -- your own jumps and rolls; other people's are as loud as their steps
	Teammate = 0.07,
	Enemy = 0.14,

	-- How many are heard at once: the nearest.
	Teammates = 1,
	Enemies = 2,
	Near = 6, -- studs: full loudness up to here
	Far = 45, -- silent from here

	-- Headphones can't tell in front from behind, so steps behind you sound duller, most of all straight behind.
	BehindHigh = -18, -- dB off the highs
	BehindMid = -6,

	Teleport = 8, -- studs in one frame: no steps for that
})
