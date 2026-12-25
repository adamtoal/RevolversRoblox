--!strict
-- Levels and daily quests, for the HUD. PLACEHOLDERS until their server side exists: it will set these attributes on each player,
-- and until then everyone shows level 1, 0 Stars and no progress.
--   Level, Stars: numbers. Quest_<Id>: progress today.

return table.freeze({
	LevelTiers = table.freeze({ 1, 25, 50 }), -- the level each badge starts at (pictures: attributes Level1.. on StarterGui.Scoreboard.Templates)
	-- Id also picks the picture: an attribute with that name on StarterGui.Hud.Templates.
	Quests = table.freeze({
		table.freeze({ Id = "Kills", Text = "Get 40 kills", Goal = 40, Stars = 60 }),
		table.freeze({ Id = "Wins", Text = "Win 4 matches", Goal = 4, Stars = 100 }),
		table.freeze({ Id = "Matches", Text = "Play 5 matches", Goal = 5, Stars = 110 }),
	}),
})
