--!strict
-- Bots (Server/Services/BotService, Server/Bots). They fill a casual match; never a ranked one. Everything here is tunable.
-- Times in seconds, distances in studs. A pair { a, b } is a random pick between the two.

return table.freeze({
	SetCooldown = 0.25, -- between two requests from the admin menu

	-- Places to go, found by themselves on every map (Bots/Navigation).
	Places = 45, -- per map, besides its spawns
	PlaceTries = 200, -- random spots looked at to find them
	PlaceSpacing = 14, -- between two places
	Agent = table.freeze({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, AgentCanClimb = true, WaypointSpacing = 4 }),
	-- Filling matches (BotService): bots take every place up to Match.MaxPlayers that no real player has. Casual matches only.
	Fill = true,
	ArriveEvery = table.freeze({ 0.15, 0.6 }), -- between two bots coming into the saloon
	ReplaceAfter = table.freeze({ 1, 3 }), -- after a player left a running match

	-- The map vote (Bots/Voter).
	VoteAfter = table.freeze({ 2, 18 }), -- seconds after it opens
	VoteAgain = table.freeze({ 0.5, 2 }), -- between second thoughts, when players voted for something else

	PathsAtOnce = 2, -- routes being worked out at the same time, for all bots together

	-- Walking (Bots/Walker).
	NearestGoal = 40, -- in a match, the next place is rather this far away or more
	GoalChoices = 6, -- random places to pick the best from
	OnwardBonus = 30, -- how much a bot would rather go on than turn back
	PlanAhead = 6, -- waypoints before the end of a route when the next one is worked out
	RestChance = 0.08, -- of standing still at a place during a match; otherwise it runs on
	StrafeTurnSpeed = 14, -- TurnSpeed in a fight
	TurnSpeed = 9, -- how fast a bot changes direction; higher = sharper
	WaypointReach = 1.8,
	Weave = 3, -- studs a run drifts to the sides of its route
	WeavePace = 0.35, -- how quickly it drifts
	GlanceEvery = table.freeze({ 1.5, 5 }), -- between looks to the side while running
	GlanceTime = table.freeze({ 0.4, 1.1 }),
	HopEvery = table.freeze({ 5, 16 }), -- a jump for no reason
	PersonalSpace = 5, -- steers around others closer than this
	Rest = table.freeze({ 0.3, 1.5 }), -- how long then
	-- In the saloon they walk to a spot (`Lobby.Nav`), face what is there and stay.
	LobbyRest = table.freeze({ 15, 45 }), -- how long
	LobbyFirst = table.freeze({ 0.5, 9 }), -- after coming in, before the first walk
	LobbyWalkers = 2, -- bots walking there at the same time, at the most
	LobbyGlance = table.freeze({ 3, 9 }), -- between looks to the side
	LobbyGlanceAngle = 35, -- degrees, to each side of what they face
	SpotRoom = 4, -- a spot with someone closer than this is taken
	SpotNear = 0.3, -- how much they prefer near spots; 0 = not at all, 1 = nearly always the nearest
	LookAround = table.freeze({ 0.6, 1.8 }), -- between glances while standing
	RollEvery = table.freeze({ 4, 11 }), -- at the soonest, and only on a straight, clear stretch
	RollRoom = 24, -- length of that stretch
	SecondJumpAfter = 0.3, -- from the jump to the double jump

	-- Getting unstuck: moving less than StuckDistance in StuckTime.
	StuckTime = 0.7,
	StuckDistance = 1.5,
	Patience = 1.5, -- running but not getting to the next waypoint: another route, then another place
	ClimbPatience = 5, -- the same on a ladder
	WanderTime = 0.6, -- no route from where it stands: steps into the open this long and asks again
	StuckTries = 4, -- jump, double jump, another route, then another place

	-- Seeing and hearing (Bots/Brain). Bots know nothing else about where others are.
	ThinkEvery = 0.12, -- between looks around; each bot at its own moment
	SightRange = 220,
	SightAngle = 75, -- degrees to each side of where they face
	Touch = 9, -- closer than this they notice you from behind
	HearShots = 120, -- how far a gunshot tells them roughly where it came from
	HearError = 0.18, -- how wrong that is, per stud of distance
	FightMemory = 15, -- seconds the place of the last shots attracts them

	-- How good they are: each bot gets one number from every pair and keeps it. Bots/Difficulty shifts them a little.
	Skill = table.freeze({
		Reaction = table.freeze({ 0.66, 1.2 }), -- from seeing someone to starting to aim (longer when far away)
		AimError = table.freeze({ 1.75, 3.6 }), -- degrees, once settled
		FirstError = table.freeze({ 2.5, 4.5 }), -- times AimError when they start to aim
		Settle = table.freeze({ 0.25, 0.55 }), -- seconds to get from there to AimError
		TurnRate = table.freeze({ 7, 12 }), -- how fast the gun follows
		Follow = table.freeze({ 7, 13 }), -- how closely they keep up with someone who moves; lower = more behind
		Lead = table.freeze({ 0.3, 1 }), -- how much of that they make up for
		Trigger = table.freeze({ 0.08, 0.48 }), -- hesitation before each shot, picked anew every time
		Memory = table.freeze({ 2.5, 6 }), -- how long they remember someone they lost
	}),
	-- Difficulty: after each match one step up if the players won most of their fights, one down if they lost most.
	AdaptStrength = 0.2, -- at the most, reactions and mistakes get this much smaller or bigger
	AdaptStep = 0.2, -- of the way from normal to that, per match
	AdaptFights = 4, -- kills + deaths a player needs to count
	AdaptAbove = 0.62, -- share of fights won
	AdaptBelow = 0.42,

	OnTarget = 1.3, -- degrees between the gun and where they mean to shoot before they pull the trigger, or
	BodyWidth = 1.2, -- this many studs beside it if that is more, and
	Impatience = 6, -- so many degrees more for every second they have been ready to shoot
	Blink = 0.6, -- seconds someone can be out of sight without the bot starting over
	MaxTurn = 200, -- degrees per second, the fastest a bot ever turns to look or aim
	TurnBuildUp = 500, -- degrees per second, every second: how quickly a turn gets up to speed; lower = a softer start
	TooClose = 5, -- studs; an enemy nearer than this is aimed at as if it were this far away
	NewMistake = table.freeze({ 0.35, 0.9 }), -- seconds between changes of the aiming mistake

	-- Playstyles. Range: the distance they like. The rest are chances from 0 to 1.
	--   Hunt: goes after someone it lost. Cover: hides after a shot. KeepGoing: fights while running its route.
	--   DodgeShot / DodgeThreat: side roll after its own shot / when shot at. Hop: jumps while strafing.
	--   Height: how much it likes high places. Seek: how much it is drawn to gunfire.
	StrafeTime = table.freeze({ 0.4, 1.2 }),
	CoverTime = table.freeze({ 0.7, 1.8 }),
	Variation = 0.25, -- each bot's own numbers differ this much from its playstyle's
	Styles = table.freeze({
		Aggressive = table.freeze({ Range = table.freeze({ 10, 35 }), Hunt = 0.9, Cover = 0.05, KeepGoing = 0.3, DodgeShot = 0.3, DodgeThreat = 0.4, Hop = 0.1, Height = 0, Seek = 0.7 }),
		Defensive = table.freeze({ Range = table.freeze({ 45, 110 }), Hunt = 0.2, Cover = 0.55, KeepGoing = 0.1, DodgeShot = 0.08, DodgeThreat = 0.55, Hop = 0.03, Height = 1.5, Seek = 0.1 }),
		Balanced = table.freeze({ Range = table.freeze({ 25, 70 }), Hunt = 0.55, Cover = 0.25, KeepGoing = 0.25, DodgeShot = 0.18, DodgeThreat = 0.45, Hop = 0.06, Height = 0.4, Seek = 0.4 }),
		Mobile = table.freeze({ Range = table.freeze({ 20, 60 }), Hunt = 0.55, Cover = 0.1, KeepGoing = 0.55, DodgeShot = 0.35, DodgeThreat = 0.5, Hop = 0.16, Height = 0.4, Seek = 0.4 }),
	}),
})
