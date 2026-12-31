--!strict
-- Levels, Stars, daily quests, weekly bounties and the daily punch card (Server/Services/ProgressService and CaseService; shown by the HUD).
-- PLACEHOLDERS: every amount here can still change.
-- What players see are attributes on each Player, set by the server once their data has loaded (Level last):
--   Stars, Quest_<Id> (progress today), Bounties (this week's, read it with Shared/Bounties), Medals (how many of each, in the order of Config/Medals.List), PunchDay (the last day the punch card was punched), Punches (how many on this card), Wins (top 3 in Free-for-All counts, like for the quests), BestStreak, XP (all of it), Level.
--   About the last round, for the winner screen: RoundBonus ("Played" or "Win", nil if it paid neither), RoundPlace (the place that was paid in Free-for-All, else nil), RoundKillXP, RoundKillStars, RoundQuestStars, RoundBountyXP.
-- A day is a UTC day, counted from 1970: os.time() // DaySeconds.

return table.freeze({
	DaySeconds = 86400,

	KillXP = 10,
	VipTimes = 2, -- the VIP pass: times this much XP and Stars for kills, matches and wins (Shared/Vip)
	KillStars = 5,
	StreakXP = 2, -- more for every kill at 5 in a row, twice this at 10, three times at 15, four times at 20 (Shared/KillPay)
	StreakStars = 2,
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

	-- Weekly bounties: harder, for XP. Each week takes one from every list (Shared/Bounties), paid out by itself when the goal is reached.
	-- Ids: Kills, Wins, Matches, or a medal's Id (Config/Medals). No Id in two lists.
	BountiesFrom = 20815, -- the day week 0 began: Monday 2026-12-28
	Bounties = table.freeze({
		table.freeze({
			table.freeze({ Id = "Kills", Text = "Get 150 kills", Goal = 150, XP = 600 }),
			table.freeze({ Id = "DoubleKill", Text = "Get 25 double kills", Goal = 25, XP = 600 }),
			table.freeze({ Id = "Bloodthirsty", Text = "Get 8 five-kill streaks", Goal = 8, XP = 700 }),
		}),
		table.freeze({
			table.freeze({ Id = "Wins", Text = "Win 12 matches", Goal = 12, XP = 800 }),
			table.freeze({ Id = "Matches", Text = "Play 25 matches", Goal = 25, XP = 800 }),
		}),
		table.freeze({
			table.freeze({ Id = "Longshot", Text = "Get 15 longshots", Goal = 15, XP = 500 }),
			table.freeze({ Id = "AirKill", Text = "Get 15 kills in the air", Goal = 15, XP = 500 }),
			table.freeze({ Id = "Payback", Text = "Get payback 20 times", Goal = 20, XP = 500 }),
			table.freeze({ Id = "Tumbleweed", Text = "Get 10 kills on a roll", Goal = 10, XP = 500 }),
			table.freeze({ Id = "PointBlank", Text = "Get 25 kills up close", Goal = 25, XP = 500 }),
		}),
	}),

	-- The daily punch card: one punch a day for the next of these, Stars or Cases of PunchCase. A missed day loses nothing; after the last a new card starts.
	PunchCard = table.freeze({
		table.freeze({ Stars = 50 }),
		table.freeze({ Stars = 100 }),
		table.freeze({ Cases = 1 }),
		table.freeze({ Stars = 200 }),
		table.freeze({ Stars = 250 }),
		table.freeze({ Stars = 300 }),
		table.freeze({ Cases = 3 }), -- the big card (StarterGui.PunchCard.Templates.Last)
	}),
	PunchCase = "Outlaw", -- Config/Cases
	GiveStars = 5000, -- for each press of the developers' Give button
})
