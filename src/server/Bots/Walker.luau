--!strict
-- Moves one bot: picks a place, follows the route to it, jumps, climbs, rolls and gets itself unstuck.
-- It only does what a player's device can: a walking direction, Jump, and the bot's own InputActions. Speeds, cooldowns and
-- distances are decided by the same Simulation as for players.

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

local Walker = {}
Walker.__index = Walker

local random = Random.new()
local function between(range: any): number
	return random:NextNumber(range[1], range[2])
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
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
		index = 1,
		goal = nil :: Vector3?,
		asking = false, -- a route is being worked out
		direction = Vector3.zero,
		restUntil = 0,
		glanceAt = 0,
		look = nil :: Vector3?,
		looking = Vector3.zAxis,
		rollAt = 0,
		secondJumpAt = nil :: number?,
		checkedAt = 0,
		checkedPosition = Vector3.zero,
		tries = 0,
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
	self.route, self.goal, self.tries, self.secondJumpAt = nil, nil, 0, nil
	self.restUntil = os.clock() + rest
end

local function area(armed: boolean): (Model?, string)
	if armed then
		local folder = Round.folder()
		return Workspace:FindFirstChild("Map") :: Model?, `Map {folder and folder:GetAttribute("Map")}`
	end
	return Workspace:FindFirstChild("Lobby") :: Model?, "Lobby"
end

-- Goes to a place, or to anywhere if none is given.
function Walker.go(self: Walker, root: BasePart, to: Vector3?)
	if self.asking then return end
	local character = self.character :: Model
	local armed = character:GetAttribute("Armed") == true
	local goal = to
	if goal == nil then
		local model, name = area(armed)
		if model == nil then return end
		local places = Navigation.places(model, name)
		if #places == 0 then return end
		for _ = 1, 8 do -- a far one if there is one
			goal = places[random:NextInteger(1, #places)]
			if not armed or ((goal :: Vector3) - root.Position).Magnitude >= Bots.NearestGoal then break end
		end
	end
	self.asking = true
	task.spawn(function()
		local route = Navigation.route(root.Position, goal :: Vector3)
		self.asking = false
		if self.character ~= character then return end -- respawned meanwhile
		if route == nil then
			self:stop(random:NextNumber(0.2, 0.6))
			return
		end
		self.route, self.index, self.goal = route, 2, goal
		self.checkedAt, self.checkedPosition = os.clock(), root.Position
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

-- Not getting anywhere: try something else each time.
function Walker.unstick(self: Walker, humanoid: Humanoid, root: BasePart)
	self.tries += 1
	self.stuckCount += 1
	if self.tries >= Bots.StuckTries then
		self:stop(0)
	elseif self.tries == Bots.StuckTries - 1 then
		local goal = self.goal
		self.route = nil
		self.direction = -self.direction -- a step back while the new route is worked out
		self:go(root, goal)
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
		self.tries = 0
		local following = route[self.index]
		if following and following.Action == Enum.PathWaypointAction.Jump then
			humanoid.Jump = true
		elseif following and following.Label == "DoubleJump" then
			humanoid.Jump = true
			self.secondJumpAt = now + Bots.SecondJumpAfter
		end
	end
	if self.index > #route then
		self:stop(between(if (self.character :: Model):GetAttribute("Armed") then Bots.Rest else Bots.LobbyRest))
		return
	end

	local wanted = flat(route[self.index].Position - feet)
	if wanted.Magnitude > 0.3 then
		wanted = wanted.Unit
		if not climbing then
			local pushed = wanted + self:avoid(position)
			if pushed.Magnitude > 0.1 then wanted = pushed.Unit end
		end
		local turned = self.direction:Lerp(wanted, 1 - math.exp(-Bots.TurnSpeed * dt))
		self.direction = if turned.Magnitude > 0.1 then turned.Unit else wanted
	end
	humanoid:Move(self.direction)

	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	if now >= self.rollAt and grounded and not Round.frozen() and self:clearAhead(feet) then
		self.rollAt = now + between(Bots.RollEvery)
		self:press("RollAction")
	end

	if (position - self.checkedPosition).Magnitude >= Bots.StuckDistance then
		self.checkedAt, self.checkedPosition = now, position
	elseif now - self.checkedAt > Bots.StuckTime then
		self.checkedAt = now
		self:unstick(humanoid, root)
	end
end

-- Standing: glances around, turning like a player moving the camera.
function Walker.stand(self: Walker, humanoid: Humanoid, root: BasePart, dt: number)
	local now = os.clock()
	humanoid:Move(Vector3.zero)
	if self.look == nil then
		self.looking = root.CFrame.LookVector
		self.look = self.looking
		self.glanceAt = now + between(Bots.LookAround)
	elseif now >= self.glanceAt then
		self.look = CFrame.Angles(0, random:NextNumber(-1.4, 1.4), 0) * (self.look :: Vector3)
		self.glanceAt = now + between(Bots.LookAround)
	end
	local turned = self.looking:Lerp(self.look :: Vector3, 1 - math.exp(-6 * dt))
	if turned.Magnitude > 0.1 then self.looking = turned.Unit end
	self:set("LookAction", self.looking)
	self:set("FaceCameraAction", true)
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
		self:stop(random:NextNumber(0.1, 0.8)) -- not all at the same moment
		self.rollAt = now + between(Bots.RollEvery)
		self.direction = if root then root.CFrame.LookVector else Vector3.zAxis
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

	if self.route and Round.state() ~= "Ended" then
		self.state = "Walking"
		if self.look then
			self.look = nil
			self:set("FaceCameraAction", false)
		end
		self:follow(humanoid, root, dt)
		return
	end
	self.state = if self.asking then "Thinking" else "Standing"
	self:stand(humanoid, root, dt)
	if now >= self.restUntil and Round.state() ~= "Ended" and humanoid.FloorMaterial ~= Enum.Material.Air then self:go(root) end
end

return Walker
