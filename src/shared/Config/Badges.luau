--!strict
-- Roblox badges: the ones on a player's Roblox profile (not the medals of a match). Given out by Server/Services/AccountBadgeService, which has the rules.
-- BadgeId: from the Creator Dashboard; 0 = not made yet, then it is skipped. Pictures: Assets/badge_art.py (on adamtoal's PC).
-- A badge can't be deleted. Five a day are free (GMT); more than that cost Robux.

export type Badge = { BadgeId: number, Name: string, How: string }

return table.freeze({
	Kills = table.freeze({ Kills100 = 100, Kills1000 = 1000, Kills5000 = 5000 }) :: { [string]: number },
	Wins = table.freeze({ FirstVictory = 1, Wins10 = 10, Wins100 = 100 }) :: { [string]: number },
	Levels = table.freeze({ Level10 = 10, Level25 = 25, Level50 = 50 }) :: { [string]: number },
	Streaks = table.freeze({ OnFire = 10, Blazing = 20 }) :: { [string]: number },
	OneGun = 500, -- kills with the same gun
	Tries = 3, -- when Roblox doesn't answer
	TryAgain = 5, -- seconds in between, longer every time

	List = table.freeze({
		Welcome = { BadgeId = 4087843503421141, Name = "Welcome to the West", How = "Join the game" },
		MetTheOwner = { BadgeId = 74096647164537, Name = "Met the Owner", How = "Play in the same server as the owner" },
		TookDownTheOwner = { BadgeId = 2199267251613737, Name = "Took Down the Owner", How = "Eliminate the owner in a match" },
		QuickDraw = { BadgeId = 2459756101088319, Name = "Quick Draw", How = "Get your first elimination" },
		FirstVictory = { BadgeId = 3281605652133463, Name = "First Victory", How = "Win a match. Top 3 counts in Free for All" },
		RideTogether = { BadgeId = 3340432505134731, Name = "Ride Together", How = "Finish a match in a party" },
		Level10 = { BadgeId = 2316264081496485, Name = "Deputy", How = "Reach level 10" },
		Level25 = { BadgeId = 942250383369650, Name = "Sheriff", How = "Reach level 25" },
		Level50 = { BadgeId = 1916261895229300, Name = "Marshal", How = "Reach level 50" },
		Kills100 = { BadgeId = 4473308052544733, Name = "Sharpshooter", How = "Get 100 eliminations" },
		Kills1000 = { BadgeId = 0, Name = "Gunslinger", How = "Get 1,000 eliminations" },
		Kills5000 = { BadgeId = 0, Name = "Legend of the West", How = "Get 5,000 eliminations" },
		Wins10 = { BadgeId = 0, Name = "Winner's Circle", How = "Win 10 matches" },
		Wins100 = { BadgeId = 0, Name = "Top of the Town", How = "Win 100 matches" },
		OnFire = { BadgeId = 0, Name = "On Fire", How = "Get a 10 killstreak" },
		Blazing = { BadgeId = 0, Name = "Can't Be Stopped", How = "Get a 20 killstreak" },
		MedalCase = { BadgeId = 0, Name = "Full Medal Case", How = "Earn every medal at least once" },
		OneTrueGun = { BadgeId = 0, Name = "One True Gun", How = "Get 500 eliminations with one gun" },
		BountyCollected = { BadgeId = 0, Name = "Bounty Collected", How = "Finish a weekly quest" },
		Regular = { BadgeId = 0, Name = "Regular", How = "Fill a whole daily punch card" },
	}) :: { [string]: Badge },
})
