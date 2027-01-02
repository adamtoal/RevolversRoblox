--!strict
-- Moves one bot: picks a place, follows the route to it, jumps, climbs, rolls and gets itself unstuck.
-- It only does what a player's device can: a walking direction, Jump, and the bot's own InputActions. Speeds, cooldowns and
-- distances are decided by the same Simulation as for players.
-- Bots/Brain steers it in a fight: `steer` replaces the route, `face` turns the body somewhere else than where it walks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bots = require(Shared:WaitForChild("Config"):WaitForChild("Bots") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Navigation = require(script.Parent:WaitForChild("Navigation") :: ModuleScript)

local FALLEN = 60 -- studs under the spawn height: out of the world
local PRESS = 0.1 -- seconds a button is held
local SIDEWAYS = 1.5 -- a stretch this straight is good for a roll
local CLIMB_REACH = 1
local STARTS = 4 -- a route that starts higher or lower than this from its feet starts on something else (a post, a roof)
local SHOULDER, FEELER, SWERVE = 1.4, 3, 0.8 -- studs to each side and ahead where it feels for corners, and how hard it steers off them
local STEP_OUT = 5 -- studs of free floor to leave a spot without a route

local Walker = {}
Walker.__index = Walker

local random = Random.new()
local spots: { [any]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any -- walker in the saloon -> the spot it stands at or walks to
local function between(range: any): number
	return random:NextNumber(range[1], range[2])
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Turns one direction towards another like a person moves their mouse: it builds up speed, has a top speed and slows down at the end.
-- `speed` is what the last call gave back (radians per second), 0 from a standstill.
function Walker.turn(from: Vector3, to: Vector3, rate: number, dt: number, speed: number): (Vector3, number)
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1))
	if angle < 1e-3 then return to, 0 end
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-3 then axis = Vector3.yAxis end -- straight behind
	local fastest = math.min(speed + math.rad(Bots.TurnBuildUp) * dt, math.rad(Bots.MaxTurn))
	local step = math.min(angle * (1 - math.exp(-rate * dt)), fastest * dt)
	return (CFrame.fromAxisAngle(axis.Unit, step) * from).Unit, if dt > 0 then step / dt else speed
end

function Walker.new(bot: Participants.Participant)
	return setmetatable({
		bot = bot,
		state = "Waiting", -- for the debug label
		stuckCount = 0, -- for the tests
		release = {} :: { [string]: number }, -- buttons held, and when to let go
		character = nil :: Model?,
		startY = 0,
		route = nil :: { PathWaypoint }?,
		next = nil :: { route: { PathWaypoint }, goal: Vector3 }?, -- worked out before arriving, so it never stops to think
		steer = nil :: Vector3?,
		face = nil :: Vector3?,
		prefer = nil :: ((Vector3) -> number)?, -- higher = a better place to go
		index = 1,
		goal = nil :: Vector3?,
		asking = false, -- a route is being worked out
		wish = nil :: Vector3?, -- where to go as soon as it is on the ground
		wanderUntil = 0, -- no route from here: runs `direction` until then
		canClimb = true,
		direction = Vector3.zero,
		restUntil = 0,
		glanceAt = 0,
		look = nil :: Vector3?,
		home = nil :: Vector3?, -- which way its spot in the saloon faces
		heading = Vector3.zAxis, -- where the body faces
		headingSpeed = 0, -- how fast that turns (Walker.turn)
		rollAt = 0,
		secondJumpAt = nil :: number?,
		checkedAt = 0,
		checkedPosition = Vector3.zero,
		tries = 0,
		progressAt = 0, -- when it last got to a next waypoint
		detourGoal = nil :: Vector3?, -- already tried another route to this one
		strayed = false, -- a fight led it away from its route
		seed = random:NextNumber(0, 1000),
		target = nil :: Vector3?, -- the current waypoint, a little to one side
		glance = nil :: Vector3?, -- looking there while running
		glanceEnds = 0,
		nextGlance = 0,
		hopAt = 0,
	}, Walker)
end

export type Walker = typeof(Walker.new(nil))

function Walker.set(self: Walker, action: string, value: any)
	self.bot.GameplayContext[action].Scriptable:Fire(value)
end

function Walker.press(self: Walker, action: string)
	self:set(action, true)
	self.release[action] = os.clock() + PRESS
end

-- Forget the route; the next one starts after `rest` seconds.
function Walker.stop(self: Walker, rest: number)
	self.route, self.next, self.goal, self.tries, self.secondJumpAt, self.wish = nil, nil, nil, 0, nil, nil
	self.restUntil = os.clock() + rest
end

local function area(armed: boolean): (Model?, string)
	if armed then
		local folder = Round.folder()
		return Workspace:FindFirstChild("Map") :: Model?, `Map {folder and folder:GetAttribute("Map")}`
	end
	return Workspace:FindFirstChild("Lobby") :: Model?, "Lobby"
end

-- A free spot in the saloon, rather a near one.
function Walker.chooseSpot(self: Walker, from: Vector3, places: { Vector3 }): Vector3?
	local best, bestScore = nil, -math.huge
	for _, place in places do
		local taken = place == spots[self]
		for other, spot in spots do
			if other ~= self and other.bot.Parent and spot == place then taken = true end
		end
		for _, who in Participants.all() do
			local root = who ~= self.bot and (Participants.character(who) or who):FindFirstChild("HumanoidRootPart")
			if root and (root.Position - place).Magnitude < Bots.SpotRoom then taken = true end
		end
		local score = random:NextNumber(0, 30) - (place - from).Magnitude * Bots.SpotNear
		if not taken and score > bestScore then best, bestScore = place, score end
	end
	return best
end

-- True while enough others are walking through the saloon.
function Walker.busy(self: Walker): boolean
	local walking = 0
	for other in spots do
		if other ~= self and other.bot.Parent and (other.route or other.asking) then walking += 1 end
	end
	return walking >= Bots.LobbyWalkers
end

-- Somewhere to go from here: the best of a few random places, and rather onward than back.
function Walker.choose(self: Walker, from: Vector3): Vector3?
	local armed = (self.character :: Model):GetAttribute("Armed") == true
	local model, name = area(armed)
	if model == nil then return nil end
	local places = Navigation.places(model, name)
	if not armed then return self:chooseSpot(from, places) end
	local best, bestScore = nil, -math.huge
	for _ = 1, math.min(Bots.GoalChoices, #places) do
		local place = places[random:NextInteger(1, #places)]
		local away = flat(place - from)
		local score = if away.Magnitude > 1 then away.Unit:Dot(self.direction) * Bots.OnwardBonus else -200
		if armed and away.Magnitude < Bots.NearestGoal then score -= 100 end
		if armed and self.prefer then score += self.prefer(place) end
		if score > bestScore then best, bestScore = place, score end
	end
	return best
end

-- A direction with free floor.
function Walker.wayOut(self: Walker, root: BasePart): Vector3
	local start = random:NextNumber(0, math.pi * 2)
	for i = 0, 7 do
		local direction = CFrame.Angles(0, start + i * math.pi / 4, 0).LookVector
		local spot = root.Position + direction * STEP_OUT
		if Navigation.clear(root.Position, spot) and not Navigation.clear(spot, spot - Vector3.yAxis * STEP_OUT) then return direction end
	end
	return -self.direction
end

-- Goes to a place, or to anywhere if none is given. In the air or on a ladder it waits until it stands: a route from there
-- starts anywhere.
function Walker.go(self: Walker, root: BasePart, to: Vector3?)
	if self.asking then return end
	local character = self.character :: Model
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	if humanoid.FloorMaterial == Enum.Material.Air then
		self.wish = to
		return
	end
	local feet = root.Position - Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2 - 1)
	local goal = to or self:choose(root.Position)
	if goal == nil then
		self:stop(1)
		return
	end
	if character:GetAttribute("Armed") ~= true then spots[self], self.home = goal, nil end
	self.asking = true
	task.spawn(function()
		local route = Navigation.route(feet, goal)
		self.asking = false
		if self.character ~= character then return end -- respawned meanwhile
		if route == nil or math.abs(route[1].Position.Y - feet.Y) > STARTS then
			self:stop(0)
			self.direction, self.wanderUntil = self:wayOut(root), os.clock() + Bots.WanderTime
			return
		end
		self.route, self.next, self.index, self.goal = route, nil, 2, goal
		self.target, self.progressAt, self.strayed = nil, os.clock(), false
		self.checkedAt, self.checkedPosition = os.clock(), root.Position
	end)
end

-- Works out the route after this one.
function Walker.planNext(self: Walker)
	local character, from = self.character, self.goal :: Vector3
	local goal = self:choose(from)
	if goal == nil then return end
	self.asking = true
	task.spawn(function()
		local route = Navigation.route(from, goal)
		self.asking = false
		if route and self.character == character and self.goal == from then self.next = { route = route, goal = goal } end
	end)
end

-- True if the next stretch of the route is long, level and straight.
function Walker.clearAhead(self: Walker, position: Vector3): boolean
	local route, direction = self.route :: { PathWaypoint }, self.direction
	for i = self.index, #route do
		local point = route[i]
		local away = point.Position - position
		if point.Action ~= Enum.PathWaypointAction.Walk or point.Label == "Climb" or point.Label == "DoubleJump" or math.abs(point.Position.Y - route[self.index].Position.Y) > 1 then return false end
		local along = flat(away):Dot(direction)
		if (flat(away) - direction * along).Magnitude > SIDEWAYS then return false end
		if along >= Bots.RollRoom then return true end
	end
	return false
end

-- A push away from anyone close in front, so bots walk around each other.
function Walker.avoid(self: Walker, position: Vector3): Vector3
	local push = Vector3.zero
	for _, other in Participants.all() do
		local root = other ~= self.bot and (Participants.character(other) or other):FindFirstChild("HumanoidRootPart")
		if not root then continue end
		local away = position - root.Position
		if math.abs(away.Y) > 5 then continue end
		away = flat(away)
		local distance = away.Magnitude
		if distance > Bots.PersonalSpace or distance < 0.01 or away:Dot(self.direction) > 0 then continue end
		-- To the side they are already on; straight ahead: everyone keeps right.
		local right = self.direction:Cross(Vector3.yAxis)
		local side = if away:Dot(right) >= -0.2 then 1 else -1
		push += right * side * (1 - distance / Bots.PersonalSpace)
	end
	return push
end

-- A push off a corner that one shoulder would catch on.
function Walker.round(self: Walker, position: Vector3, wanted: Vector3): Vector3
	local right = wanted:Cross(Vector3.yAxis) * SHOULDER
	local low = position - Vector3.yAxis -- waist height: over kerbs, not over crates
	local freeRight, freeLeft = Navigation.clear(low + right, low + right + wanted * FEELER), Navigation.clear(low - right, low - right + wanted * FEELER)
	if freeRight == freeLeft then return Vector3.zero end
	return (if freeRight then right else -right) / SHOULDER * SWERVE
end

-- Works out a new route to the same place; if that was tried already, it picks another place.
function Walker.detour(self: Walker)
	local goal = self.goal
	self.stuckCount += 1
	if goal == nil or goal == self.detourGoal then
		self:stop(0)
		return
	end
	self:stop(0)
	self.detourGoal, self.wish = goal, goal
end

-- Nobody runs exactly through the middle: a spot up to Weave studs beside the waypoint, if that is open floor.
function Walker.aside(self: Walker, position: Vector3): Vector3
	local route = self.route :: { PathWaypoint }
	local point, after = route[self.index], route[self.index + 1]
	local along = flat(point.Position - position)
	if after == nil or along.Magnitude < 0.5 or point.Action ~= Enum.PathWaypointAction.Walk or after.Action ~= Enum.PathWaypointAction.Walk or point.Label == "Climb" or after.Label == "Climb" then return point.Position end
	local side = along.Unit:Cross(Vector3.yAxis) * math.clamp(math.noise(os.clock() * Bots.WeavePace, self.seed) * 2, -1, 1) * Bots.Weave
	local spot = point.Position + side
	local over = Vector3.new(spot.X, position.Y, spot.Z)
	local room = over + side * 0.7 -- as wide as a body
	if Navigation.clear(position, room) and not Navigation.clear(over, spot - Vector3.yAxis) then return spot end
	return point.Position
end

-- Looks around while running and hops now and then, like people do.
function Walker.fidget(self: Walker, humanoid: Humanoid)
	local now = os.clock()
	if now >= self.nextGlance then
		self.glance = CFrame.Angles(0, math.rad(random:NextNumber(25, 75)) * (if random:NextNumber() < 0.5 then 1 else -1), 0) * self.direction
		self.glanceEnds = now + between(Bots.GlanceTime)
		self.nextGlance = self.glanceEnds + between(Bots.GlanceEvery)
	elseif now >= self.glanceEnds then
		self.glance = nil
	end
	if now >= self.hopAt then
		if self.hopAt > 0 and humanoid.FloorMaterial ~= Enum.Material.Air then humanoid.Jump = true end
		self.hopAt = now + between(Bots.HopEvery)
	end
end

-- Not getting anywhere: try something else each time.
function Walker.unstick(self: Walker, humanoid: Humanoid)
	self.tries += 1
	self.stuckCount += 1
	if self.tries >= Bots.StuckTries then
		self:stop(0)
	elseif self.tries == Bots.StuckTries - 1 then
		self.direction = -self.direction -- a step back while the new route is worked out
		self:detour()
	else
		humanoid.Jump = true
		if self.tries > 1 then self.secondJumpAt = os.clock() + Bots.SecondJumpAfter end
	end
end

function Walker.follow(self: Walker, humanoid: Humanoid, root: BasePart, dt: number)
	local now, position = os.clock(), root.Position
	local feet = position - Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2)
	local route = self.route :: { PathWaypoint }
	local climbing = humanoid:GetState() == Enum.HumanoidStateType.Climbing

	-- Next waypoint: near enough, or already gone past.
	while self.index <= #route do
		local point = route[self.index]
		local away, before = point.Position - feet, flat(point.Position - route[self.index - 1].Position)
		local reached
		if point.Label == "Climb" then
			reached = away.Y < CLIMB_REACH and flat(away).Magnitude < 4
		else
			reached = math.abs(away.Y) < 4 and (flat(away).Magnitude < Bots.WaypointReach or (flat(away).Magnitude < 4 and before.Magnitude > 0.1 and flat(away):Dot(before) < 0))
		end
		if not reached then break end
		self.index += 1
		self.tries, self.target, self.progressAt = 0, nil, now
		local following = route[self.index]
		if following and following.Action == Enum.PathWaypointAction.Jump then
			humanoid.Jump = true
		elseif following and following.Label == "DoubleJump" then
			humanoid.Jump = true
			self.secondJumpAt = now + Bots.SecondJumpAfter
		end
	end
	local armed = (self.character :: Model):GetAttribute("Armed") == true
	if armed and #route - self.index < Bots.PlanAhead and self.next == nil and not self.asking then self:planNext() end
	if self.index > #route then
		local after = self.next
		if after and random:NextNumber() > Bots.RestChance then
			self.route, self.goal, self.next, self.index, self.target = after.route, after.goal, nil, 2, nil
			route = after.route
		else
			self.home = if armed then nil else Navigation.faces[self.goal :: Vector3]
			self:stop(between(if armed then Bots.Rest else Bots.LobbyRest))
			return
		end
	end

	-- Still running, but not getting any further along the route (it fell off, or circles around something).
	local climb = climbing or route[self.index].Label == "Climb"
	if now - self.progressAt > (if climb then Bots.ClimbPatience else Bots.Patience) then
		self:detour()
		return
	end

	self.target = self.target or self:aside(position)
	local wanted = flat(self.target :: Vector3 - feet)
	-- Sharper turns close to the waypoint, or it would run in circles around it.
	local turnSpeed = Bots.TurnSpeed * math.max(1, 6 / math.max(wanted.Magnitude, 0.5))
	if wanted.Magnitude > 0.3 then
		local near = wanted.Magnitude < FEELER
		wanted = wanted.Unit
		if not climbing then
			local pushed = wanted + self:avoid(position)
			if not near and not climb then pushed += self:round(position, wanted) end
			if pushed.Magnitude > 0.1 then wanted = pushed.Unit end
		end
		local turned = self.direction:Lerp(wanted, 1 - math.exp(-turnSpeed * dt))
		self.direction = if turned.Magnitude > 0.1 then turned.Unit else wanted
	end
	humanoid:Move(self.direction)
	if armed and not climb then self:fidget(humanoid) else self.glance = nil end

	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	if armed and now >= self.rollAt and grounded and not Round.frozen() and self:clearAhead(feet) then
		self.rollAt = now + between(Bots.RollEvery)
		self:press("RollAction")
	end

	if (position - self.checkedPosition).Magnitude >= Bots.StuckDistance then
		self.checkedAt, self.checkedPosition = now, position
	elseif now - self.checkedAt > Bots.StuckTime then
		self.checkedAt = now
		self:unstick(humanoid)
	end
end

-- Standing: glances around.
function Walker.stand(self: Walker, humanoid: Humanoid)
	local now = os.clock()
	humanoid:Move(Vector3.zero)
	if (self.character :: Model):GetAttribute("Armed") ~= true then -- in the saloon: calmly, always back to what it faces
		if self.look == nil or now >= self.glanceAt then
			local home = self.home or self.heading
			self.home = home
			self.look = if self.look ~= home then home else CFrame.Angles(0, math.rad(random:NextNumber(-1, 1) * Bots.LobbyGlanceAngle), 0) * home
			self.glanceAt = now + between(Bots.LobbyGlance)
		end
		return
	end
	if self.look == nil then
		self.look = self.heading
		self.glanceAt = now + between(Bots.LookAround)
	elseif now >= self.glanceAt then
		self.look = CFrame.Angles(0, random:NextNumber(-1.4, 1.4), 0) * (self.look :: Vector3)
		self.glanceAt = now + between(Bots.LookAround)
	end
end

-- The one place that turns the body: to what it aims at, looks at or runs towards, never in one snap.
function Walker.turnBody(self: Walker, humanoid: Humanoid, root: BasePart, dt: number)
	local climbing = humanoid:GetState() == Enum.HumanoidStateType.Climbing
	local wanted = flat(self.face or self.look or self.glance or self.direction)
	if climbing or wanted.Magnitude < 0.05 then
		self.heading = flat(root.CFrame.LookVector).Unit
	else
		self.heading, self.headingSpeed = Walker.turn(self.heading, wanted.Unit, if self.face then 25 else 9, dt, self.headingSpeed)
		self:set("LookAction", self.heading)
	end
	self:set("FaceCameraAction", not climbing) -- on a ladder the game turns it
end

-- Every frame, on the server.
function Walker.step(self: Walker, dt: number)
	local character, now = Participants.character(self.bot), os.clock()
	if character == nil or character.Parent == nil or self.bot:FindFirstChild("GameplayContext") == nil then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or humanoid.Health <= 0 then return end
	if character ~= self.character then
		self.character = character
		self.startY = if root then root.Position.Y else 0
		spots[self], self.home = nil, nil
		self:stop(if character:GetAttribute("Armed") == true then random:NextNumber(0.1, 0.8) else between(Bots.LobbyFirst)) -- not all at the same moment
		self.rollAt = now + between(Bots.RollEvery)
		self.direction = if root then root.CFrame.LookVector else Vector3.zAxis
		self.heading, self.look, self.canClimb, self.wanderUntil = self.direction, nil, true, 0
	end
	if root == nil or root.Position.Y < self.startY - FALLEN then
		humanoid.Health = 0 -- fell out of the world: SpawnService brings it back
		return
	end

	for action, at in self.release do
		if now >= at then
			self:set(action, false)
			self.release[action] = nil
		end
	end
	if self.secondJumpAt and now >= self.secondJumpAt then
		self.secondJumpAt = nil
		self:press("JumpAction")
	end

	if Round.waiting() and character:GetAttribute("Armed") then -- the countdown: it isn't stuck
		self.checkedAt, self.progressAt = now, now
		humanoid:Move(Vector3.zero)
		return
	end

	self:act(humanoid, root, dt)
	-- Only the ladder on its route. Otherwise it also climbs railings, crates and other people, and hangs there.
	local point = self.steer == nil and self.route and self.route[self.index]
	local canClimb = point and (point.Label == "Climb" or humanoid:GetState() == Enum.HumanoidStateType.Climbing) or false
	if canClimb ~= self.canClimb then
		self.canClimb = canClimb
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, canClimb)
	end
	self:turnBody(humanoid, root, dt)
end

-- Where to walk now.
function Walker.act(self: Walker, humanoid: Humanoid, root: BasePart, dt: number)
	local now = os.clock()
	if self.steer or self.route == nil then self.glance = nil end
	if Round.state() == "Ended" then
		self:stand(humanoid)
		return
	end
	if self.steer or self.route then self.look = nil end
	if self.steer then
		local turned = self.direction:Lerp(self.steer, 1 - math.exp(-Bots.StrafeTurnSpeed * dt))
		self.direction = if turned.Magnitude > 0.1 then turned.Unit else self.steer
		humanoid:Move(if self.steer == Vector3.zero then Vector3.zero else self.direction)
		self.checkedAt, self.strayed = now, true
		return
	elseif self.route and self.strayed then
		local goal = self.goal -- the old route starts somewhere else
		self:stop(0)
		self.strayed, self.wish = false, goal
		humanoid:Move(self.direction)
		return
	elseif self.route then
		self.state = "Walking"
		self:follow(humanoid, root, dt)
		return
	end
	if now < self.wanderUntil then
		humanoid:Move(self.direction)
		return
	end
	local rested, grounded = now >= self.restUntil, humanoid.FloorMaterial ~= Enum.Material.Air
	self.state = if self.asking then "Thinking" else "Standing"
	if rested and (self.character :: Model):GetAttribute("Armed") == true and (self.asking or not grounded) then
		self.look = nil
		humanoid:Move(self.direction) -- keeps running while the route is worked out (about 0.1 s)
	else
		self:stand(humanoid)
	end
	if not rested or not grounded then return end
	if (self.character :: Model):GetAttribute("Armed") ~= true and self:busy() then return end
	self:go(root, self.wish)
end

return Walker
