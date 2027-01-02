--!strict
-- One bot's fighting: what it sees and hears, whom it fights, how it aims and moves meanwhile. Walker does the walking.
-- Fair on purpose. It only knows about others it can see (range, angle, nothing in between) or heard shooting. Its mistakes go
-- into where it aims, before the shot; then it presses the same fire button as a player and ShotService decides, so nothing
-- is ever a sure hit. It treats players and bots alike. All numbers: Config/Bots.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bots = require(Shared:WaitForChild("Config"):WaitForChild("Bots") :: ModuleScript) :: any
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Revolver = require(Shared:WaitForChild("Revolver") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Difficulty = require(script.Parent:WaitForChild("Difficulty") :: ModuleScript)
local Walker = require(script.Parent:WaitForChild("Walker") :: ModuleScript)

local SHOT_AT_ME = math.cos(math.rad(6)) -- a shot this close to my direction was meant for me
local COVER_REACH = { 7, 12, 17 } -- studs around it that a bot looks for cover
local STEP_AHEAD = 4 -- studs it checks for walls and edges while strafing
local DROP = 9 -- studs down that count as an edge
local ALLY_ROOM = 2.5 -- a teammate this close to the line of fire: hold it

type Known = {
	character: Model,
	position: Vector3, -- where it was last seen or heard
	velocity: Vector3,
	at: number, -- when
	visible: boolean,
	since: number, -- in sight from then on
	reaction: number,
}

local Brain = {}
Brain.__index = Brain

local random = Random.new()
local function between(range: any): number
	return random:NextNumber(range[1], range[2])
end
local function chance(p: number): boolean
	return random:NextNumber() < p
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
local function bell(): number -- about -2.5 to 2.5, mostly near 0
	return (random:NextNumber() + random:NextNumber() + random:NextNumber() - 1.5) * 2
end
local function rootOf(character: Model?): BasePart?
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local names: { string } = {}
for name in Bots.Styles do table.insert(names, name) end
table.sort(names)

function Brain.new(bot: Participants.Participant)
	local skill: { [string]: number } = {}
	for name, range in Bots.Skill do skill[name] = between(range) end
	local slowness = Difficulty.slowness()
	local styleName = names[random:NextInteger(1, #names)]
	local style: { [string]: any } = {}
	for name, value in Bots.Styles[styleName] do
		local own = 1 + random:NextNumber(-Bots.Variation, Bots.Variation)
		style[name] = if type(value) == "number" then value * own else { value[1] * own, value[2] * own }
	end
	local self = setmetatable({
		bot = bot,
		walker = Walker.new(bot),
		talent = skill, -- its own, before difficulty
		skill = table.clone(skill),
		slowness = slowness,
		styleName = styleName,
		style = style,
		character = nil :: Model?,
		thinkAt = 0,
		known = {} :: { [any]: Known },
		shots = {} :: { [any]: number }, -- everyone's ShotCount when last looked at
		lastFight = nil :: Vector3?,
		lastFightAt = 0,
		alert = nil :: { at: Vector3, from: number, to: number }?, -- shot at from somewhere: turns to look there
		target = nil :: any,
		targetAt = 0,
		belief = Vector3.zero, -- where it thinks the target's chest is
		aim = Vector3.zAxis, -- where the gun points
		aimSpeed = 0, -- how fast that turns (Walker.turn)
		mistake = Vector2.zero, -- degrees
		mistakeGoal = Vector2.zero,
		mistakeAt = 0,
		fireAt = 0,
		moveUntil = 0,
		hideAt = nil :: Vector3?,
		side = 1,
	}, Brain)
	self.walker.prefer = function(place: Vector3): number
		local score = random:NextNumber(0, 40) + place.Y * style.Height
		if self.lastFight and os.clock() - self.lastFightAt < Bots.FightMemory then
			score -= (place - self.lastFight).Magnitude * style.Seek
		end
		return score
	end
	self:adapt()
	return self
end

export type Brain = typeof(Brain.new(nil))

-- Takes over the current difficulty: when it is made and at the start of a match.
function Brain.adapt(self: Brain)
	self.slowness = Difficulty.slowness()
	for _, name in { "Reaction", "AimError", "Settle" } do self.skill[name] = self.talent[name] * self.slowness end
end

function Brain.calm(self: Brain)
	self.target, self.hideAt, self.alert = nil, nil, nil
	self.walker.steer, self.walker.face = nil, nil
end

local rays = RaycastParams.new()
rays.FilterType, rays.RespectCanCollide = Enum.RaycastFilterType.Exclude, true

local function clear(from: Vector3, to: Vector3): boolean
	return Workspace:Raycast(from, to - from, rays) == nil
end

-- Looks and listens. Fills `known`.
function Brain.sense(self: Brain, character: Model, root: BasePart, head: BasePart)
	local now = os.clock()
	local everyone = Participants.all()
	local bodies: { Instance } = {}
	for _, who in everyone do
		local body = Participants.character(who)
		if body then table.insert(bodies, body) end
	end
	rays.FilterDescendantsInstances = bodies

	for _, who in everyone do
		local body = Participants.character(who)
		local other = rootOf(body)
		if who == self.bot or body == nil or other == nil then continue end
		local humanoid = body:FindFirstChildOfClass("Humanoid")
		local enemy = Participants.enemies(self.bot, who)
		local away = other.Position - root.Position
		local distance = away.Magnitude

		-- A gunshot: roughly where it came from, and whether it was meant for me.
		local count = other:GetAttribute("ShotCount") or 0
		if count > (self.shots[who] or 0) and distance < Bots.HearShots then
			local wrong = distance * Bots.HearError
			local heard = other.Position + Vector3.new(random:NextNumber(-wrong, wrong), 0, random:NextNumber(-wrong, wrong))
			self.lastFight, self.lastFightAt = heard, now
			local known = self.known[who]
			if enemy and not (known and known.visible) then
				self.known[who] = { character = body, position = heard, velocity = Vector3.zero, at = now, visible = false, since = 0, reaction = self.skill.Reaction }
			end
			local direction = other:GetAttribute("ShotDirection")
			if enemy and typeof(direction) == "Vector3" and direction:Dot(-away.Unit) > SHOT_AT_ME then
				if self.target == nil then
					local from = now + self.skill.Reaction * random:NextNumber(0.8, 1.3)
					self.alert = { at = heard, from = from, to = from + between(Bots.LookAround) }
				elseif chance(self.style.DodgeThreat) then
					self:dodge(root, away)
				end
			end
		end
		self.shots[who] = count
		if not enemy then continue end

		local known = self.known[who]
		if known and known.character ~= body or humanoid == nil or humanoid.Health <= 0 then
			self.known[who] = nil -- it died, or came back somewhere else
			if self.target == who then self:lost(false) end
			if humanoid == nil or humanoid.Health <= 0 then continue end
			known = nil
		end
		local angle = math.deg(math.acos(math.clamp(root.CFrame.LookVector:Dot(away.Unit), -1, 1)))
		local otherHead = body:FindFirstChild("Head") :: BasePart?
		local visible = distance < Bots.SightRange and (angle < Bots.SightAngle or distance < Bots.Touch)
			and (clear(head.Position, other.Position) or otherHead ~= nil and clear(head.Position, otherHead.Position))
		if visible then
			if known == nil or not known.visible then
				-- Slower to notice someone far off or at the edge of its view; quicker if it was expecting them.
				local blink = known ~= nil and known.since > 0 and now - known.at < Bots.Blink
				local slow = 0.8 + distance / 250 + angle / 200 - (if known then 0.25 else 0)
				known = { character = body, position = other.Position, velocity = Vector3.zero, at = now, visible = true, since = if blink then (known :: Known).since else now, reaction = self.skill.Reaction * slow * random:NextNumber(0.8, 1.3) }
				self.known[who] = known
			end
			assert(known)
			known.position, known.velocity, known.at = other.Position, other.AssemblyLinearVelocity, now
		elseif known then
			known.visible = false
			if now - known.at > self.skill.Memory then self.known[who] = nil end
		end
	end
	for who in self.known do
		if who.Parent == nil then self.known[who] = nil end
	end
	for who in self.shots do
		if who.Parent == nil then self.shots[who] = nil end
	end
end

-- The target is out of sight or dead: go after it, or forget it.
function Brain.lost(self: Brain, alive: boolean)
	local known = self.known[self.target]
	self:calm()
	local root = rootOf(self.character)
	if alive and known and root and chance(self.style.Hunt) then
		self.walker:stop(0)
		self.walker:go(root, known.position)
	end
end

-- The nearest enemy in sight long enough to have noticed, rather the one it is already fighting.
function Brain.pickTarget(self: Brain, root: BasePart)
	local now = os.clock()
	local best, bestScore = nil, math.huge
	for who, known in self.known do
		if not known.visible or now - known.since < known.reaction then continue end
		local score = (known.position - root.Position).Magnitude
		if who == self.target then score *= 0.6 end
		if known.character:FindFirstChildOfClass("ForceField") then score += 300 end
		if score < bestScore then best, bestScore = who, score end
	end
	if best == self.target then return end
	if best == nil then
		-- Only gone for a moment, behind a post or so: stay on it.
		local known = self.known[self.target]
		if known and now - known.at < Bots.Blink then return end
		self:lost(true)
		return
	end
	if self.target == nil then self.aim, self.aimSpeed = root.CFrame.LookVector, 0 end
	self.target, self.targetAt = best, now
	self.belief = self.known[best].position
	self.fireAt = now + between(Bots.Skill.Trigger) * self.slowness
	self.moveUntil = 0
end

function Brain.dodge(self: Brain, root: BasePart, toward: Vector3)
	local direction = flat(toward)
	if self.target == nil or direction.Magnitude < 1 then return end
	self.side = if chance(0.5) then 1 else -1
	local sideways = direction.Unit:Cross(Vector3.yAxis) * self.side
	if not self:safe(root, sideways * 3) then
		self.side *= -1
		sideways = -sideways
		if not self:safe(root, sideways * 3) then return end
	end
	self.walker.steer, self.walker.direction, self.hideAt = sideways, sideways, nil
	self.moveUntil = os.clock() + 0.7
	self.walker:press("RollAction")
end

-- No wall and no edge that way.
function Brain.safe(self: Brain, root: BasePart, direction: Vector3): boolean
	local ahead = direction * STEP_AHEAD
	return clear(root.Position, root.Position + ahead) and not clear(root.Position + ahead, root.Position + ahead - Vector3.yAxis * (DROP + 3))
end

-- The nearest spot around it that the enemy can't see.
function Brain.findCover(self: Brain, root: BasePart, enemy: Vector3): Vector3?
	local start = random:NextNumber(0, math.pi * 2)
	for _, reach in COVER_REACH do
		for i = 0, 7 do
			local angle = start + i * math.pi / 4
			local spot = root.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach
			if clear(root.Position, spot) and not clear(spot, spot - Vector3.yAxis * (DROP + 3)) and not clear(enemy, spot) then return spot end
		end
	end
	return nil
end

-- What its feet do in a fight, changed every second or so.
function Brain.move(self: Brain, humanoid: Humanoid, root: BasePart, known: Known)
	local now, walker, style = os.clock(), self.walker, self.style
	local away = flat(known.position - root.Position)
	if away.Magnitude < 0.5 then return end
	local toward = away.Unit

	if self.hideAt then
		local left = flat(self.hideAt - root.Position)
		walker.state = "Hiding"
		walker.steer = if left.Magnitude > 1.5 then left.Unit else Vector3.zero
		if now < self.moveUntil then return end
		self.hideAt = nil
	end
	if now >= self.moveUntil then
		self.moveUntil = now + between(Bots.StrafeTime)
		if walker.route and chance(style.KeepGoing) then
			walker.steer = nil
			return
		end
		if chance(0.65) then self.side *= -1 end
		local distance = away.Magnitude
		local closer = if distance > style.Range[2] then 0.9 elseif distance < style.Range[1] then -0.8 else random:NextNumber(-0.35, 0.35)
		walker.steer = (toward:Cross(Vector3.yAxis) * self.side + toward * closer).Unit
		if chance(style.Hop) then
			humanoid.Jump = true
			if chance(0.4) then walker.secondJumpAt = now + Bots.SecondJumpAfter end
		end
	end
	local steer = walker.steer
	walker.state = "Fighting"
	if steer and steer ~= Vector3.zero and humanoid.FloorMaterial ~= Enum.Material.Air and not self:safe(root, steer) then
		self.side *= -1
		local other = toward:Cross(Vector3.yAxis) * self.side
		walker.steer = if self:safe(root, other) then other elseif self:safe(root, toward) then toward else Vector3.zero
		self.moveUntil = now + between(Bots.StrafeTime)
	end
end

function Brain.teammateInTheWay(self: Brain, from: Vector3, distance: number): boolean
	for _, who in Participants.all() do
		local root = who ~= self.bot and Participants.team(who) ~= nil and not Participants.enemies(self.bot, who) and rootOf(Participants.character(who))
		if not root then continue end
		local away = root.Position - from
		local along = away:Dot(self.aim)
		if along > 0 and along < distance and (away - self.aim * along).Magnitude < ALLY_ROOM then return true end
	end
	return false
end

-- Every frame of a fight: the gun follows where it thinks the target is, plus its mistake; then the trigger.
function Brain.shoot(self: Brain, character: Model, root: BasePart, known: Known, dt: number)
	local now, skill = os.clock(), self.skill
	local muzzle = Revolver.origin(character)
	local body = rootOf(known.character)
	if muzzle == nil or body == nil then return end

	-- It sees where the target is only while it is in sight, and always a little late.
	local seen = if known.visible then body.Position else known.position
	self.belief = self.belief:Lerp(seen, 1 - math.exp(-skill.Follow * dt))
	-- Right next to each other every step is a big angle, so nobody keeps up with it exactly.
	local gap = flat(self.belief - root.Position)
	if gap.Magnitude < Bots.TooClose then self.belief += (if gap.Magnitude > 0.1 then gap.Unit else flat(self.aim)) * (Bots.TooClose - gap.Magnitude) end
	local believed = self.belief + (if known.visible then flat(known.velocity) * skill.Lead / skill.Follow else Vector3.zero)

	if now >= self.mistakeAt then
		self.mistakeAt = now + between(Bots.NewMistake)
		self.mistakeGoal = Vector2.new(bell(), bell() * 0.7)
	end
	self.mistake = self.mistake:Lerp(self.mistakeGoal, 1 - math.exp(-6 * dt))
	local size = skill.AimError * (1 + (skill.FirstError - 1) * math.exp(-(now - self.targetAt) / skill.Settle))

	local from = muzzle
	local straight = CFrame.lookAt(from, believed)
	local wanted = (straight * CFrame.Angles(math.rad(self.mistake.Y * size), math.rad(self.mistake.X * size), 0)).LookVector
	self.aim, self.aimSpeed = Walker.turn(self.aim, wanted, skill.TurnRate, dt, self.aimSpeed)
	self.walker.face = self.aim
	self.walker:set("AimAction", self.aim)

	if now < self.fireAt or not known.visible or time() < (root:GetAttribute("FireReadyAt") or 0) then return end
	-- Close enough? A near target is big, and the longer it waits the less it cares.
	local near = math.deg(math.atan(Bots.BodyWidth / (believed - from).Magnitude)) + (now - self.fireAt) * Bots.Impatience
	if self.aim:Dot(wanted) < math.cos(math.rad(math.min(math.max(Bots.OnTarget, near), 12))) then return end
	if known.character:FindFirstChildOfClass("ForceField") or self:teammateInTheWay(from, (believed - from).Magnitude) then return end
	self.walker:press("FireAction")
	self.fireAt = now + 0.2 + between(Bots.Skill.Trigger) * self.slowness -- the cooldown itself is the simulation's
	self.mistakeAt = 0
	-- Right after a shot is the moment to get out of the way.
	if chance(self.style.Cover) then
		local cover = self:findCover(root, known.position)
		if cover then self.hideAt, self.moveUntil = cover, now + between(Bots.CoverTime) end
	elseif chance(self.style.DodgeShot) then
		self:dodge(root, known.position - root.Position)
	end
end

-- Every frame, on the server.
function Brain.step(self: Brain, dt: number)
	local character = Participants.character(self.bot)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root, head = rootOf(character), character and character:FindFirstChild("Head") :: BasePart?
	if character ~= self.character then
		self.character = character
		table.clear(self.known)
		self:calm()
		self.thinkAt = os.clock() + random:NextNumber(0, Bots.ThinkEvery)
	end
	local fighting = character and humanoid and root and head and humanoid.Health > 0 and not Round.frozen() and character:FindFirstChild("Revolver")
	if fighting then
		assert(character and humanoid and root and head)
		local now = os.clock()
		if now >= self.thinkAt and self.walker.character == character and self.bot:FindFirstChild("GameplayContext") then
			self.thinkAt = now + Bots.ThinkEvery * random:NextNumber(0.8, 1.2)
			self:sense(character, root, head)
			self:pickTarget(root)
			local known = self.known[self.target]
			if known then
				if humanoid:GetState() == Enum.HumanoidStateType.Climbing then self.walker.steer = nil else self:move(humanoid, root, known) end
			end
		end
		local known = self.known[self.target]
		local alert = self.alert
		if known then
			self:shoot(character, root, known, dt)
		elseif alert and now >= alert.from then
			local toward = flat(alert.at - root.Position)
			local look = flat(root.CFrame.LookVector).Unit
			self.walker.face = if toward.Magnitude > 1 then toward.Unit else look
			if now > alert.to then self.alert, self.walker.face = nil, nil end
		end
	elseif self.target then
		self:calm()
	end
	self.walker:step(dt)
end

return Brain
