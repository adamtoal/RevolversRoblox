--!strict
-- The small key hints on the screen.

return table.freeze({
	-- "F Inspect", at the bottom after a spawn (InspectHintController).
	InspectTimes = 3, -- spawns that show it each time you join, until you have inspected your gun once
	InspectTime = 3, -- seconds it stays
	Fade = 0.25, -- seconds to come and to go
})
