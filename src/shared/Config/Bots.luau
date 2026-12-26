--!strict
-- Bots (Server/Services/BotService, Server/Bots). They fill a casual match; never a ranked one. Everything here is tunable.
-- Times in seconds, distances in studs. A pair { a, b } is a random pick between the two.

return table.freeze({
	-- Developers only (the same people as Config/HitDebug): the bot buttons in Studio's test panel, the SetBots remote.
	DevControls = true,
	SetCooldown = 0.25, -- between one developer's requests

	-- Places to go, found by themselves on every map (Bots/Navigation).
	Places = 45, -- per map, besides its spawns
	PlaceTries = 200, -- random spots looked at to find them
	PlaceSpacing = 14, -- between two places
	Agent = table.freeze({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, AgentCanClimb = true, WaypointSpacing = 4 }),
	PathsAtOnce = 2, -- routes being worked out at the same time, for all bots together

	-- Walking (Bots/Walker).
	NearestGoal = 40, -- in a match, the next place is at least this far away
	TurnSpeed = 9, -- how fast a bot changes direction; higher = sharper
	WaypointReach = 1.8,
	PersonalSpace = 5, -- steers around others closer than this
	Rest = table.freeze({ 0.2, 1.6 }), -- standing still at a place during a match
	LobbyRest = table.freeze({ 2, 10 }), -- and in the saloon
	LookAround = table.freeze({ 0.6, 1.8 }), -- between glances while standing
	RollEvery = table.freeze({ 4, 11 }), -- at the soonest, and only on a straight, clear stretch
	RollRoom = 24, -- length of that stretch
	SecondJumpAfter = 0.3, -- from the jump to the double jump

	-- Getting unstuck: moving less than StuckDistance in StuckTime.
	StuckTime = 0.7,
	StuckDistance = 1.5,
	StuckTries = 4, -- jump, double jump, another route, then another place
})
