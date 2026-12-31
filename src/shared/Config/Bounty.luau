--!strict
-- The Bounty mode: everyone for themselves, the highest bounty when the time is up wins. The rules: Shared/Bounty.

return table.freeze({
	Start = 100, -- dollars everyone begins with, and nobody goes below
	Kill = 200, -- for every kill
	Streak = 500, -- extra for reaching one of these kills in a row
	Streaks = table.freeze({ 5, 10, 15, 20 }),
	Keep = 0.5, -- of a bounty is left after dying; nobody gets the rest
	Step = 10, -- bounties are cut to whole tens

	-- The leader's outline, for everyone and through walls (TeamOutlineController).
	ShowEvery = 5, -- seconds
	ShowFor = 1,
	ShowFade = 0.15, -- of those, to come and to go

	-- Medals (Shared/Medals)
	Robbery = 1000, -- the bounty of who you take down
	BigScore = 2000, -- your own
	AtLarge = 60, -- seconds in the lead without dying
	LastCall = 30, -- seconds before the end
})
