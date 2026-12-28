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
	List = table.freeze({ -- rarest first
		{ Id = "LivingLegend", Name = "Living Legend", Image = "rbxassetid://116295313084760" },
		{ Id = "StoneCold", Name = "Stone Cold", Image = "rbxassetid://113580128777979" },
		{ Id = "Unstoppable", Name = "Unstoppable", Image = "rbxassetid://100157624839399" },
		{ Id = "TripleKill", Name = "Triple Kill", Image = "rbxassetid://89043072346188" },
		{ Id = "OutOfLuck", Name = "Out of Luck", Image = "rbxassetid://99703107156535" },
		{ Id = "Bloodthirsty", Name = "Bloodthirsty", Image = "rbxassetid://127158242982980" },
		{ Id = "FirstBlood", Name = "First Blood", Image = "rbxassetid://93480774436865" },
		{ Id = "SkeetShot", Name = "Skeet Shot", Image = "rbxassetid://123701474026686" },
		{ Id = "AirKill", Name = "Air Kill", Image = "rbxassetid://133547397009012" },
		{ Id = "Longshot", Name = "Longshot", Image = "rbxassetid://125630711009088" },
		{ Id = "Tumbleweed", Name = "Tumbleweed", Image = "rbxassetid://91732951134202" },
		{ Id = "DoubleKill", Name = "Double Kill", Image = "rbxassetid://130128737337873" },
		{ Id = "Payback", Name = "Payback", Image = "rbxassetid://78093185548023" },
		{ Id = "PointBlank", Name = "Point Blank", Image = "rbxassetid://76427256487118" },
	}),
})
