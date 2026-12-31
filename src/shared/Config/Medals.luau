--!strict
-- Medals for special kills, shown under the score to whoever got the kill. They pay nothing.
-- Rules: Shared/Medals. Handed out by Server/Services/MedalService, shown by Client/Controllers/MedalController.
-- Pictures are drawn by Assets/medal_art.py (on adamtoal's PC).

return table.freeze({
	DoubleTime = 5, -- seconds for two kills
	TripleTime = 10, -- seconds for three kills, first to last
	Bloodthirsty = 5, -- kills without dying
	Unstoppable = 10,
	StoneCold = 15,
	LivingLegend = 20,
	OutOfLuck = 5, -- the run of kills you have to end
	LongshotRange = 100, -- studs, at least
	PointBlankRange = 10, -- studs, at most
	AirHeight = 1.5, -- studs between the feet and the ground to count as in the air, so steps and kerbs don't
	RollGrace = 0.4, -- seconds after a roll that still count as the roll

	Most = 3, -- medals for one kill; the ones first in List win
	Hold = 1.9, -- seconds they stay
	List = table.freeze({ -- rarest first. How is for the medal case; it repeats the numbers above and in Config/Bounty
		{ Id = "LivingLegend", Name = "Living Legend", How = "Get 20 kills without dying", Image = "rbxassetid://116295313084760" },
		{ Id = "StoneCold", Name = "Stone Cold", How = "Get 15 kills without dying", Image = "rbxassetid://113580128777979" },
		{ Id = "BigScore", Name = "Big Score", How = "Reach a $2,000 bounty", Image = "rbxassetid://122023076636150" },
		{ Id = "StillAtLarge", Name = "Still at Large", How = "Have the highest bounty for a minute without dying", Image = "rbxassetid://136516555499993" },
		{ Id = "EleventhHour", Name = "Eleventh Hour", How = "Take the highest bounty in the last 30 seconds", Image = "rbxassetid://100210227612582" },
		{ Id = "Unstoppable", Name = "Unstoppable", How = "Get 10 kills without dying", Image = "rbxassetid://100157624839399" },
		{ Id = "TripleKill", Name = "Triple Kill", How = "Get 3 kills within 10 seconds", Image = "rbxassetid://89043072346188" },
		{ Id = "HighwayRobbery", Name = "Highway Robbery", How = "Take out someone with a bounty of $1,000 or more", Image = "rbxassetid://94079589533245" },
		{ Id = "OutOfLuck", Name = "Out of Luck", How = "Take out someone on a streak of 5 or more", Image = "rbxassetid://99703107156535" },
		{ Id = "Bloodthirsty", Name = "Bloodthirsty", How = "Get 5 kills without dying", Image = "rbxassetid://127158242982980" },
		{ Id = "FirstBlood", Name = "First Blood", How = "Get the first kill of a match", Image = "rbxassetid://93480774436865" },
		{ Id = "BountyCollected", Name = "Bounty Collected", How = "Take out the player with the highest bounty", Image = "rbxassetid://76343425377706" },
		{ Id = "SkeetShot", Name = "Skeet Shot", How = "Shoot someone who is in the air", Image = "rbxassetid://123701474026686" },
		{ Id = "AirKill", Name = "Air Kill", How = "Get a kill while you are in the air", Image = "rbxassetid://133547397009012" },
		{ Id = "Longshot", Name = "Longshot", How = "Get a kill from 100 studs away or more", Image = "rbxassetid://125630711009088" },
		{ Id = "Tumbleweed", Name = "Tumbleweed", How = "Get a kill during a roll or right after it", Image = "rbxassetid://91732951134202" },
		{ Id = "MostWanted", Name = "Most Wanted", How = "Take the highest bounty of the match", Image = "rbxassetid://87998546117015" },
		{ Id = "DoubleKill", Name = "Double Kill", How = "Get 2 kills within 5 seconds", Image = "rbxassetid://130128737337873" },
		{ Id = "Payback", Name = "Payback", How = "Take out whoever got you last", Image = "rbxassetid://78093185548023" },
		{ Id = "PointBlank", Name = "Point Blank", How = "Get a kill from right up close", Image = "rbxassetid://76427256487118" },
	}),
})
