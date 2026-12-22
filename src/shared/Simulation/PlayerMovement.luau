--!strict
-- Simulation group: player movement. Runs inside the simulation: see the rules in Simulation/init.luau.
--   Running: fixed speed. Third person: the character turns toward where it walks (Roblox's normal
--   behaviour). First person: it faces the camera, so the gun stays in view.
--   Abilities, all on one shared cooldown (Config/Movement.SharedAbilityCooldown):
--     double jump (jump again in the air, once per time in the air), roll forward, dodge left/right
--     (on the ground only). Adam's animations play in place; this code moves the character.
-- The server runs the same code, so it decides cooldowns, distances and speeds: a modified client
-- can't dash farther or more often.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local Animations = require(Shared:WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript)
local Movement = require(Shared:WaitForChild("Config"):WaitForChild("Movement") :: ModuleScript)
local Validate = require(Shared:WaitForChild("Validate") :: ModuleScript)

local group = {}

group.Actions = {
	-- Where shots go: the direction from the gun's muzzle to the aim point, sent by CameraController every frame.
	{ Name = "AimAction", Type = Enum.InputActionType.Direction3D, Scriptable = true },
	-- The camera's look direction, always. Dodges go left/right of it; in first person the character faces
	-- it. Kept apart from AimAction so the body doesn't turn when the aim point gets nearer or farther.
	{ Name = "LookAction", Type = Enum.InputActionType.Direction3D, Scriptable = true },
	-- True in first person: face LookAction. False in third person: turn toward where you walk.
	{ Name = "FaceCameraAction", Type = Enum.InputActionType.Bool, Scriptable = true },
	{ Name = "RollAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.R, Enum.KeyCode.ButtonB } },
	{ Name = "DodgeLeftAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.Q, Enum.KeyCode.ButtonL1 } },
	{ Name = "DodgeRightAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.E, Enum.KeyCode.ButtonR1 } },
	-- Double jump uses Roblox's built-in JumpAction (Space, controller A), so it needs no action here.
}

local animations: { [string]: Animation } = {}
for _, name in { "DoubleJump", "RollForward", "DodgeLeft", "DodgeRight" } do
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

-- Roll and dodge wall check: a box the width of the body, from 1.5 studs above the floor to head height.
local BOX_SIZE = Vector3.new(2, 4, 1)
local BOX_RAISE = 0.3 -- box centre above the root
local WALL_GAP = 0.1 -- stop this far short of a wall
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude

local function getAction(context: Instance, name: string): InputAction?
	return context:FindFirstChild(name) :: InputAction?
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

-- Returns true while a roll or dodge is moving the character.
local function simulateAbilities(player: Player, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number): boolean
	local now = time()
	local alive = humanoid.Health > 0
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local readyAt = root:GetAttribute("AbilityReadyAt") or 0
	local endsAt = root:GetAttribute("AbilityEndsAt") or 0
	local busy = now < endsAt

	-- Read every press each step, so a press held from before the cooldown ended doesn't count later.
	local jumpPressed = pressed(root, player:FindFirstChild("JumpAction", true) :: InputAction?, "JumpWasHeld")
	local rollPressed = pressed(root, getAction(context, "RollAction"), "RollWasHeld")
	local leftPressed = pressed(root, getAction(context, "DodgeLeftAction"), "DodgeLeftWasHeld")
	local rightPressed = pressed(root, getAction(context, "DodgeRightAction"), "DodgeRightWasHeld")

	local doubleJumped = root:GetAttribute("DoubleJumpUsed") == true
	if grounded then
		doubleJumped = false
	end

	if alive and not busy and now >= readyAt then
		if jumpPressed and not grounded and not doubleJumped then
			-- Upward speed that rises DoubleJumpHeight under the current gravity.
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X, math.sqrt(2 * Workspace.Gravity * Movement.DoubleJumpHeight), v.Z)
			doubleJumped = true
			readyAt = now + Movement.SharedAbilityCooldown
			playAnimation(humanoid, "DoubleJump")
		elseif grounded and (rollPressed or leftPressed or rightPressed) then
			local direction: Vector3, distance: number, duration: number, animation: string
			local facing = flat(root.CFrame.LookVector) or Vector3.zAxis
			if rollPressed then
				-- Forward: where the character faces (the camera in first person, the walking direction in third).
				direction, distance, duration, animation = facing, Movement.RollDistance, Movement.RollDuration, "RollForward"
			else
				-- Straight left or right of where the camera faces.
				local look = cameraLook(context)
				local forward = if look then flat(look) or facing else facing
				local right = forward:Cross(Vector3.yAxis)
				direction = if rightPressed then right else -right
				distance, duration = Movement.DodgeDistance, Movement.DodgeDuration
				animation = if rightPressed then "DodgeRight" else "DodgeLeft"
			end
			root:SetAttribute("AbilityVelocity", direction * (distance / duration))
			endsAt = now + duration
			busy = true
			readyAt = now + Movement.SharedAbilityCooldown
			playAnimation(humanoid, animation)
		end
	end

	-- While rolling or dodging: slide the character a fixed distance each step, ignoring the movement keys.
	-- The Humanoid slows anything that sets its speed, so the position is moved directly. A box cast
	-- ahead (from just above step height to head height) stops it at walls, so it never passes through.
	if busy and alive then
		local velocity = root:GetAttribute("AbilityVelocity")
		if typeof(velocity) == "Vector3" and velocity.Magnitude > 0 then
			local direction = velocity.Unit
			local wanted = velocity.Magnitude * deltaTime
			castParams.FilterDescendantsInstances = { root.Parent :: Instance }
			local boxCenter = root.CFrame.Rotation + root.Position + Vector3.yAxis * BOX_RAISE
			local hit = Workspace:Blockcast(boxCenter, BOX_SIZE, direction * (wanted + WALL_GAP), castParams)
			local move = if hit then math.max(0, hit.Distance - WALL_GAP) else wanted
			root.CFrame += direction * move
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
		end
	end

	root:SetAttribute("AbilityReadyAt", readyAt)
	root:SetAttribute("AbilityEndsAt", endsAt)
	root:SetAttribute("DoubleJumpUsed", doubleJumped)
	return busy
end

local function simulateFacing(humanoid: Humanoid, root: BasePart, context: Instance, busy: boolean)
	local faceAction = getAction(context, "FaceCameraAction")
	local look = cameraLook(context)
	local faceCamera = faceAction ~= nil and faceAction:GetState() == true and look ~= nil
	-- Roblox's own turn-toward-walking, only when not facing the camera and not mid-roll or dodge.
	-- Set inside the simulation: writes from outside it get reset on predicted characters.
	local autoRotate = not faceCamera and not busy
	if humanoid.AutoRotate ~= autoRotate then
		humanoid.AutoRotate = autoRotate
	end
	if not faceCamera or humanoid.Health <= 0 then return end

	local forward = flat(look :: Vector3)
	if forward == nil then return end -- looking straight up/down: keep the current facing
	root.CFrame = CFrame.lookAlong(root.Position, forward)
end

function group.SimulatePlayer(player: Player, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	local busy = simulateAbilities(player, humanoid, root, context, deltaTime)
	-- WalkSpeed is a predicted Humanoid property, so no attribute is needed. Set every step so nothing
	-- (a client exploit, another script) can keep a different speed. Zero mid-roll: the roll moves the character itself.
	local speed = if busy then 0 else Movement.WalkSpeed
	if humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
	simulateFacing(humanoid, root, context, busy)
end

return group

