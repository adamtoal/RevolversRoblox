--!strict
-- Animates OTHER players' characters on this screen. Under Server Authority each client only runs the
-- simulation (and Roblox's Animate script) for its own character, and those animations don't reach
-- other players, so without this everyone else glides around in a T-pose-ish stand.
-- Visual only, outside the simulation. Driven by what this client can see of each character:
--   running, idle, jumping and falling from how the character moves (speeds the run up to match);
--   the revolver Hold pose while it carries a revolver;
--   showing off the gun (SpawnMove or InspectMove, ShowOffEnds);
--   roll, double jump and Fire from the attributes the simulation writes on the HumanoidRootPart
--   (AbilityEndsAt + RollAnimation, DoubleJumpUsed, ShotCount).
-- Locomotion animations come from the character's own Animate script, so Adam's run animation is used.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Animations = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript)

local Revolver = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Revolver") :: ModuleScript)

local RUN_ANIMATION_SPEED = 16 -- studs/s at which the run animation plays at normal speed
local MOVING = 1 -- studs/s: slower than this counts as standing
local GROUND_CHECK = 1.2 -- studs below the feet that still count as on the ground
local FADE = 0.2
local LOOK_EVERY = 1 / 30 -- seconds between checks of what someone is doing; the animations themselves run every frame

local player = Players.LocalPlayer

local RemoteAnimationController = {}

type Watched = {
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
	animator: Animator,
	lastPosition: Vector3,
	speed: number,
	nextLook: number,
	ground: RaycastParams,
	ids: { [string]: string }, -- of the locomotion animations
	locomotion: AnimationTrack?,
	showOff: AnimationTrack?,
	showOffEnds: number,
	connections: { RBXScriptConnection },
}

local watched: { [Model]: Watched } = {}
local animationCache: { [string]: Animation } = {}

local function animation(id: string): Animation
	local cached = animationCache[id]
	if cached == nil then
		cached = Instance.new("Animation")
		cached.AnimationId = id
		animationCache[id] = cached
	end
	return cached
end

local function track(w: Watched, id: string, priority: Enum.AnimationPriority): AnimationTrack?
	if id == "" then return nil end
	local existing = w.animator:GetTrackByAnimationId(id)
	if existing then return existing end
	local ok, loaded = pcall(w.animator.LoadAnimation, w.animator, animation(id))
	if not ok then return nil end
	loaded.Priority = priority
	return loaded
end

-- The first Animation under the character's Animate script for a state ("run", "idle", "jump", "fall").
local function animateId(w: Watched, state: string): string
	if w.ids[state] then return w.ids[state] end
	local animate = w.character:FindFirstChild("Animate")
	local value = animate and animate:FindFirstChild(state)
	local anim = value and value:FindFirstChildOfClass("Animation")
	if anim == nil then return "" end -- not streamed in yet
	w.ids[state] = anim.AnimationId
	return anim.AnimationId
end

local function playOnce(w: Watched, id: string, priority: Enum.AnimationPriority, fade: number?)
	local t = track(w, id, priority)
	if t then
		t:Play(fade)
	end
end

local function unwatch(character: Model)
	local w = watched[character]
	if w == nil then return end
	for _, connection in w.connections do
		connection:Disconnect()
	end
	watched[character] = nil
end

local function watch(character: Model)
	if watched[character] then return end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if root == nil or humanoid == nil or animator == nil then return end

	local ground = RaycastParams.new()
	ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { character }
	ground.CollisionGroup = Participants.BODIES
	local w: Watched = {
		character = character,
		root = root,
		humanoid = humanoid,
		animator = animator,
		lastPosition = root.Position,
		speed = 0,
		nextLook = os.clock() + math.random() * LOOK_EVERY, -- not everyone in the same frame
		ground = ground,
		ids = {},
		locomotion = nil,
		showOff = nil,
		showOffEnds = 0,
		connections = {},
	}
	watched[character] = w

	local lastShots = root:GetAttribute("ShotCount") or 0
	table.insert(w.connections, root:GetAttributeChangedSignal("ShotCount"):Connect(function()
		local shots = root:GetAttribute("ShotCount") or 0
		if shots > lastShots then
			playOnce(w, Animations.Fire, Enum.AnimationPriority.Action3, 0)
		end
		lastShots = shots
	end))
	table.insert(w.connections, root:GetAttributeChangedSignal("AbilityEndsAt"):Connect(function()
		local name = root:GetAttribute("RollAnimation")
		local id = if typeof(name) == "string" then (Animations :: any)[name] else nil
		if typeof(id) == "string" then
			playOnce(w, id, Enum.AnimationPriority.Action2)
		end
	end))
	table.insert(w.connections, root:GetAttributeChangedSignal("DoubleJumpUsed"):Connect(function()
		if root:GetAttribute("DoubleJumpUsed") == true then
			playOnce(w, Animations.DoubleJump, Enum.AnimationPriority.Action2)
		end
	end))
	table.insert(w.connections, character.AncestryChanged:Connect(function()
		if character.Parent == nil then
			unwatch(character)
		end
	end))
end

local function update(deltaTime: number)
	-- Find other players' and bots' characters (they may stream in and out).
	for _, other in Participants.all() do
		local character = Participants.character(other)
		if other ~= player and character and character.Parent and watched[character] == nil then
			watch(character)
		end
	end

	for character, w in watched do
		if character.Parent == nil or w.root.Parent == nil then
			unwatch(character)
			continue
		end

		-- Speed from how far it moved this frame (smoothed), not from replicated velocity.
		local position = w.root.Position
		local moved = Vector3.new(position.X - w.lastPosition.X, 0, position.Z - w.lastPosition.Z)
		w.lastPosition = position
		if deltaTime > 0 then
			w.speed += (moved.Magnitude / deltaTime - w.speed) * math.min(1, deltaTime * 10)
		end

		local now = os.clock()
		if now < w.nextLook then continue end
		w.nextLook = now + LOOK_EVERY

		local dead = w.humanoid.Health <= 0
		local legs = w.humanoid.HipHeight + w.root.Size.Y / 2
		local grounded = Workspace:Raycast(position, Vector3.new(0, -(legs + GROUND_CHECK), 0), w.ground) ~= nil

		-- Locomotion: one looping track at a time.
		local state = if not grounded then "fall" elseif w.speed > MOVING then "run" else "idle"
		local id = animateId(w, state)
		local wanted = if dead then nil else track(w, id, Enum.AnimationPriority.Core)
		if wanted ~= w.locomotion then
			if w.locomotion then
				w.locomotion:Stop(FADE)
			end
			if wanted then
				wanted:Play(FADE)
			end
			w.locomotion = wanted
		elseif wanted and not wanted.IsPlaying and wanted.Looped then
			wanted:Play(FADE) -- something from the server took it away
		end
		if wanted and state == "run" then
			wanted:AdjustSpeed(math.clamp(w.speed / RUN_ANIMATION_SPEED, 0.5, 2))
		end

		-- The revolver Hold pose, while the character carries a revolver.
		local hold = if not dead and character:FindFirstChild("Revolver") then track(w, Animations.Hold, Enum.AnimationPriority.Action) else nil
		if hold and not hold.IsPlaying then
			hold:Play()
		end

		-- Showing off the gun, after a spawn or to inspect it, from where it is by now. A new end time means a new move, or
		-- that a shot or a roll cut it short.
		local endsAt = (w.root:GetAttribute("ShowOffEnds") :: number?) or 0
		local left = endsAt - time()
		local move = Revolver.showOffMove(character)
		if dead or (hold and endsAt ~= w.showOffEnds) then
			w.showOffEnds = endsAt
			if w.showOff then
				w.showOff:Stop(if dead then 0 else 0.1)
				w.showOff = nil
			end
			local t = if not dead and move and left > 0 then track(w, move.Id, Enum.AnimationPriority.Action2) else nil
			if t and move then
				t:Play(0)
				t.TimePosition = math.max(0, move.Length - left)
				w.showOff = t
			end
		end
		if w.showOff and move then
			w.showOff:AdjustSpeed(if left > move.Length then 0 else 1)
		end
	end
end

-- Start animating a character now (update() finds players' characters itself; this is for tests).
RemoteAnimationController.watch = watch

function RemoteAnimationController.start()
	-- Have the spawn and inspect moves ready before the first one plays.
	task.spawn(function()
		local list = {}
		for _, moves in { Animations.Spawn, Animations.Inspect } do
			for _, move in moves do
				table.insert(list, animation(move.Id))
			end
		end
		Downloads.later(Downloads.MATCH, list)
	end)
	RunService.Heartbeat:Connect(update)
end

return RemoteAnimationController
