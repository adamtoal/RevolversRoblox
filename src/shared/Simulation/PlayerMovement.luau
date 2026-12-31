--!strict
-- Simulation group: player movement. Runs inside the simulation: see the rules in Simulation/init.luau.
--   Running: fixed speed. Third person: the character turns toward where it walks (Roblox's normal
--   behaviour). First person: it faces the camera, so the gun stays in view.
--   Abilities, all on one shared cooldown (Config/Movement.SharedAbilityCooldown):
--     double jump (jump again in the air, once per time in the air) and roll (toward where you move)
--     on the ground only. Adam's animations play in place; this code moves the character.
-- The server runs the same code, so it decides cooldowns, distances and speeds: a modified client
-- can't dash farther or more often.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local Animations = require(Shared:WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript)
local Movement = require(Shared:WaitForChild("Config"):WaitForChild("Movement") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Validate = require(Shared:WaitForChild("Validate") :: ModuleScript)

local group = {}

group.Actions = {
	-- Where shots go: the direction from the gun's muzzle to the aim point, sent by CameraController every frame.
	{ Name = "AimAction", Type = Enum.InputActionType.Direction3D, Scriptable = true },
	-- The camera's look direction, always. In first person the character faces it.
	-- Kept apart from AimAction so the body doesn't turn when the aim point gets nearer or farther.
	{ Name = "LookAction", Type = Enum.InputActionType.Direction3D, Scriptable = true },
	-- True in first person: face LookAction. False in third person: turn toward where you walk.
	{ Name = "FaceCameraAction", Type = Enum.InputActionType.Bool, Scriptable = true },
	{ Name = "RollAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl, Enum.KeyCode.ButtonB }, Scriptable = true }, -- Scriptable: the button on a phone (TouchController)
	-- Double jump uses Roblox's built-in JumpAction (Space, controller A), so it needs no action here.
}

local animations: { [string]: Animation } = {}
for _, name in { "DoubleJump", "RollForward", "RollBackward", "DodgeLeft", "DodgeRight" } do
	local animation = Instance.new("Animation")
	animation.AnimationId = (Animations :: any)[name]
	animations[name] = animation
end

-- Never keep a track between steps: a rollback can replace it. Look it up each time.
local function playAnimation(humanoid: Humanoid, name: string)
	local animation = animations[name]
	if animation.AnimationId == "" or RunService:IsResimulating() then return end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then return end
	local track = animator:GetTrackByAnimationId(animation.AnimationId) or animator:LoadAnimation(animation)
	track:Play()
end

-- Roll wall check: a box the width of the body, from 1.5 studs above the floor to head height.
local BOX_SIZE = Vector3.new(2, 4, 1)
local BOX_RAISE = 0.3 -- box centre above the root
local WALL_GAP = 0.1 -- stop this far short of a wall
-- First person: a roll this far sideways (0-1) plays a side roll instead of the forward roll.
local SIDE_ROLL = 0.7
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.CollisionGroup = Participants.BODIES -- walls stop a roll, other characters don't

local function nearLadder(root: BasePart): boolean
	for _, part in Workspace:GetPartBoundsInBox(CFrame.new(root.Position), Movement.LadderBox) do
		if part:IsA("TrussPart") then return true end
	end
	return false
end

local function getAction(context: Instance, name: string): InputAction?
	return context:FindFirstChild(name) :: InputAction?
end

-- Roblox's own jump action; a bot has one in its GameplayContext. Remembered: looking for it goes through every menu the player has (9,000 things,
-- 0.1 ms), and this runs on every step, again on every rollback. Not game state: it is always the same one, looked up again if it is gone.
local jumpActions: { [Instance]: InputAction } = setmetatable({}, { __mode = "k" }) :: any
local function jumpAction(player: Instance): InputAction?
	local known = jumpActions[player]
	if known and known:IsDescendantOf(player) then return known end
	local found = player:FindFirstChild("JumpAction", true) :: InputAction?
	if found then jumpActions[player] = found end
	return found
end

-- True on the step a button goes down. Remembers last step's state in an attribute (rolled back too).
local function pressed(root: BasePart, action: InputAction?, key: string): boolean
	local held = action ~= nil and action:GetState() == true
	local wasHeld = root:GetAttribute(key) == true
	root:SetAttribute(key, held)
	return held and not wasHeld
end

-- The camera's look direction from LookAction, or nil if missing or invalid (clients control it).
local function cameraLook(context: Instance): Vector3?
	local action = getAction(context, "LookAction")
	local look = if action then action:GetState() else nil
	return if Validate.direction(look) then look :: Vector3 else nil
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else nil
end

-- Double jump and roll. Roll state lives in attributes (AbilityEndsAt, RollDirection) so rollbacks restore it.
local function simulateAbilities(player: any, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	local now = time()
	local alive = humanoid.Health > 0
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local readyAt = root:GetAttribute("AbilityReadyAt") or 0
	local endsAt = root:GetAttribute("AbilityEndsAt") or 0
	local busy = now < endsAt

	-- Read every press each step, so a press held from before the cooldown ended doesn't count later.
	local jumpPressed = pressed(root, jumpAction(player), "JumpWasHeld")
	local rollPressed = pressed(root, getAction(context, "RollAction"), "RollWasHeld")

	local doubleJumped = root:GetAttribute("DoubleJumpUsed") == true
	if grounded then
		doubleJumped = false
	end

	-- No new abilities outside a match (Shared/Round.frozen, or unarmed in the lobby); a roll already going finishes.
	if alive and not busy and now >= readyAt and not Round.frozen() and (root.Parent :: Instance):GetAttribute("Armed") ~= false then
		if jumpPressed and not grounded and not doubleJumped then
			-- Upward speed that rises DoubleJumpHeight under the current gravity.
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X, math.sqrt(2 * Workspace.Gravity * Movement.DoubleJumpHeight), v.Z)
			doubleJumped = true
			readyAt = now + Movement.SharedAbilityCooldown
			playAnimation(humanoid, "DoubleJump")
		elseif grounded and rollPressed then
			-- Roll toward where you're moving; standing still, toward where the character faces.
			local facing = flat(root.CFrame.LookVector) or Vector3.zAxis
			local direction = flat(humanoid.MoveDirection) or facing
			local duration, animation = Movement.RollDuration, "RollForward"
			local faceAction = getAction(context, "FaceCameraAction")
			if faceAction ~= nil and faceAction:GetState() == true then
				-- First person: the body keeps facing the camera, so pick the animation by direction.
				-- Sideways uses Adam's side rolls, backward his backward roll.
				local side = direction:Dot(facing:Cross(Vector3.yAxis)) -- +1 = right, -1 = left
				if math.abs(side) > SIDE_ROLL then
					duration = Movement.DodgeDuration
					animation = if side > 0 then "DodgeRight" else "DodgeLeft"
				elseif direction:Dot(facing) < 0 then
					animation = "RollBackward"
				end
			else
				-- Third person: turn to face the roll, so the forward roll matches it.
				root.CFrame = CFrame.lookAlong(root.Position, direction)
			end
			root:SetAttribute("RollDirection", direction)
			root:SetAttribute("RollAnimation", animation) -- other players' screens play the same one (RemoteAnimationController)
			endsAt = now + duration
			busy = true
			readyAt = now + Movement.SharedAbilityCooldown
			playAnimation(humanoid, animation)
		end
	end

	-- While rolling: you keep full control. The Humanoid walks as normal (so you can steer, and keep
	-- running when the roll ends), and the roll adds speed on top so the total is RollSpeed. With no
	-- movement keys held, the roll carries on in its last direction at RollSpeed. The extra speed moves
	-- the character directly (the Humanoid slows anything that sets its speed); a box cast ahead, from
	-- just above step height to head height, stops it at walls so it never passes through.
	if busy and alive then
		local stored = root:GetAttribute("RollDirection")
		local steer = flat(humanoid.MoveDirection)
		local direction = steer or (if typeof(stored) == "Vector3" then flat(stored) else nil)
		if direction then
			local extraSpeed = if steer then Movement.RollSpeed - Movement.WalkSpeed else Movement.RollSpeed
			local wanted = math.max(0, extraSpeed) * deltaTime
			castParams.FilterDescendantsInstances = { root.Parent :: Instance }
			local boxCenter = root.CFrame.Rotation + root.Position + Vector3.yAxis * BOX_RAISE
			local hit = Workspace:Blockcast(boxCenter, BOX_SIZE, direction * (wanted + WALL_GAP), castParams)
			local move = if hit then math.max(0, hit.Distance - WALL_GAP) else wanted
			root.CFrame += direction * move
			root:SetAttribute("RollDirection", direction)
		end
	end

	root:SetAttribute("AbilityReadyAt", readyAt)
	root:SetAttribute("AbilityEndsAt", endsAt)
	root:SetAttribute("DoubleJumpUsed", doubleJumped)
end

-- The countdown on the map before a match: they stand where they spawned.
local function still(root: BasePart): boolean
	return Round.waiting() and (root.Parent :: Instance):GetAttribute("Armed") == true
end

local function simulateFacing(humanoid: Humanoid, root: BasePart, context: Instance)
	local faceAction = getAction(context, "FaceCameraAction")
	local look = cameraLook(context)
	local faceCamera = faceAction ~= nil and faceAction:GetState() == true and look ~= nil
	-- Roblox's own turn-toward-walking (also mid-roll, so steering turns the roll), unless facing the camera.
	-- Set inside the simulation: writes from outside it get reset on predicted characters.
	local autoRotate = not faceCamera and not still(root)
	if humanoid.AutoRotate ~= autoRotate then
		humanoid.AutoRotate = autoRotate
	end
	if not faceCamera or humanoid.Health <= 0 then return end

	local forward = flat(look :: Vector3)
	if forward == nil then return end -- looking straight up/down: keep the current facing
	root.CFrame = CFrame.lookAlong(root.Position, forward)
end

function group.SimulatePlayer(player: any, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	simulateAbilities(player, humanoid, root, context, deltaTime)
	-- WalkSpeed is a predicted Humanoid property, so no attribute is needed. Set every step so nothing
	-- (a client exploit, another script) can keep a different speed. Unchanged mid-roll: the roll adds on top.
	local waiting = still(root)
	local speed, jump = if waiting then 0 else Movement.WalkSpeed, if waiting then 0 else Movement.JumpPower
	if humanoid.WalkSpeed ~= speed then humanoid.WalkSpeed = speed end
	if humanoid.JumpPower ~= jump then humanoid.JumpPower = jump end
	if player:IsA("Player") then -- bots: Bots/Walker decides
		local climbs = nearLadder(root)
		if humanoid:GetStateEnabled(Enum.HumanoidStateType.Climbing) ~= climbs then humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, climbs) end
	end
	simulateFacing(humanoid, root, context)
end

return group

