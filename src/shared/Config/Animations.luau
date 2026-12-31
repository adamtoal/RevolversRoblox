--!strict
-- Animation asset IDs, by the names in docs/ASSETS.md. Adam uploads, vrzxc pastes the IDs here.
-- Empty string = not uploaded yet; code must skip it instead of erroring.

return table.freeze({
	Hold = "rbxassetid://99063724363764", -- looping, right arm only, priority Action
	Fire = "rbxassetid://130763799177145", -- the kick, then the cylinder whirls until the next shot (tools/gun_animations.py; without the whirl: 108977478060232). 0.75 s; play with track:Play(0) and priority Action3 so it shows during rolls
	DoubleJump = "rbxassetid://138793581152070",
	RollForward = "rbxassetid://72958491244758",
	RollBackward = "rbxassetid://131215033140776", -- first person, rolling backward; same length as RollForward
	DodgeLeft = "rbxassetid://135403957001086",
	DodgeRight = "rbxassetid://96838673077147",
	-- Showing off the gun on every spawn in a match: a random one, never the same twice in a row (SpawnService).
	-- Length in seconds, as made in tools/spawn_moves.luau. All end in the Hold pose.
	SpawnLead = 0.35, -- seconds it waits on its first frame, so nobody misses the start while the character loads in
	Spawn = table.freeze({
		{ Name = "Quick Draw", Id = "rbxassetid://106627135553946", Length = 0.8 },
		{ Name = "Twirl", Id = "rbxassetid://80887135684899", Length = 1.3 },
		{ Name = "Toss", Id = "rbxassetid://105362875897290", Length = 1.3 },
		{ Name = "Cylinder Check", Id = "rbxassetid://127441854417168", Length = 1.35 },
		{ Name = "Outlaw Spin", Id = "rbxassetid://72874214874988", Length = 1.25 },
		{ Name = "Barrel Up", Id = "rbxassetid://96237399525663", Length = 1.15 },
	}),
	-- Looking at the gun (F, or X on a controller): a random one, never the same twice in a row. Made in tools/inspect_moves.luau.
	-- Whoosh: seconds into the move, halfway through each turn of the gun; it is heard then (InspectSoundController). No turns, no sound.
	Inspect = table.freeze({
		{ Name = "Look Over", Id = "rbxassetid://98371519890357", Length = 3.1 },
		{ Name = "Cylinder Spin", Id = "rbxassetid://77114400181937", Length = 2.9 },
		{ Name = "Slow Twirl", Id = "rbxassetid://98993770008746", Length = 2.6, Whoosh = { 0.49, 0.81, 1.51, 1.83 } },
		{ Name = "Smoke Blow", Id = "rbxassetid://127034510564081", Length = 2.7, Whoosh = { 1.78, 2 } },
		{ Name = "Flip and Catch", Id = "rbxassetid://132968976450325", Length = 2.45, Whoosh = { 0.62, 0.86, 1.1 } },
		{ Name = "Hammer Check", Id = "rbxassetid://118478811161875", Length = 2.5 },
		-- Moves that belong to one gun (Skin) go last; that gun always uses its own. Vanish: made in tools/vanish_move.luau; the gun melts away in it (SkinFx.RedCloud).
		{ Name = "Vanish", Id = "rbxassetid://131477769302134", Length = 3.6, Whoosh = { 3.03 }, Skin = "RedCloud" },
		-- Shards: made in tools/shards_move.luau; the plates float off and snap back on in it (SkinFx.Rift).
		{ Name = "Shards", Id = "rbxassetid://116535737976932", Length = 4.1, Whoosh = { 2.69, 2.94, 3.16, 3.41 }, Skin = "Rift" },
	}) :: { { Name: string, Id: string, Length: number, Whoosh: { number }?, Skin: string? } },
})
