--!strict
-- Levels, Stars, daily quests and the daily case (Server/Services/ProgressService and CaseService; shown by the HUD).
-- PLACEHOLDERS: every amount here can still change.
-- What players see are attributes on each Player, set by the server once their data has loaded (Level last):
--   Stars, Quest_<Id> (progress today), DailyCase (the last day it was claimed), XP (all of it), Level.
--   About the last round, for the winner screen: RoundBonus ("Played" or "Win", nil if it paid neither), RoundPlace (the place that was paid in Free-for-All, else nil), RoundQuestStars.
-- A day is a UTC day, counted from 1970: os.time() // DaySeconds.

return table.freeze({
	DaySeconds = 86400,

	KillXP = 10,
	KillStars = 5,
	MatchKills = 1, -- kills someone needs in a match to be paid for finishing or winning it (and for it to count in the quests)
	MatchXP = 50, -- for finishing a match
	WinXP = 50, -- on top of MatchXP
	MatchStars = 10,
	WinStars = 15, -- on top of MatchStars
	-- Free-for-All pays by place instead, on top of MatchXP and MatchStars. Each counts as a win for the quests.
	-- Places are shared on equal kills; nobody is first then, so a shared first place is paid as second.
	Places = table.freeze({
		table.freeze({ Text = "1st place", XP = 75, Stars = 25 }),
		table.freeze({ Text = "2nd place", XP = 50, Stars = 15 }),
		table.freeze({ Text = "3rd place", XP = 25, Stars = 10 }),
	}),
	MinMatchTime = 30, -- seconds; a match that ended sooner (everyone left) pays nothing for finishing or winning

	-- XP from level n to n + 1: FirstLevelXP + (n - 1) * MoreXPPerLevel. Level 25 is about 60 matches, level 50 about 220.
	FirstLevelXP = 100,
	MoreXPPerLevel = 25,
	LevelTiers = table.freeze({ 1, 25, 50 }), -- the level each badge starts at (pictures: attributes Level1.. on StarterGui.Scoreboard.Templates)

	-- Paid out by itself when the goal is reached. Ids are what ProgressService counts: Kills, Wins, Matches.
	-- Id also picks the picture: an attribute with that name on StarterGui.Hud.Templates.
	Quests = table.freeze({
		table.freeze({ Id = "Kills", Text = "Get 40 kills", Goal = 40, Stars = 60 }),
		table.freeze({ Id = "Wins", Text = "Win 4 matches", Goal = 4, Stars = 100 }),
		table.freeze({ Id = "Matches", Text = "Play 5 matches", Goal = 5, Stars = 110 }),
	}),

	DailyCase = "Outlaw", -- one of these free each day (Config/Cases)
	GiveStars = 5000, -- for each press of the developers' Give button
})
