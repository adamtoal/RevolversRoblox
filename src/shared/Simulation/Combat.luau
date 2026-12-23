--!strict
-- Simulation group: revolver combat. Hold pose, firing input and the fire cooldown.
-- Runs inside the simulation: see the rules in Simulation/init.luau.
-- A shot only bumps the `ShotCount` attribute and records `ShotDirection`. Whether it hit anyone is
-- decided by the server only, outside the simulation (Server/Services/ShotService), because a kill
-- must never be predicted and then undone.

local RunService = game:GetService("RunService")

local Shared = script.Parent.Parent
local Animations = require(Shared:WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript)
local Combat = require(Shared:WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Validate = require(Shared:WaitForChild("Validate") :: ModuleScript)

local group = {}

group.Actions = {
	{ Name = "FireAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 } },
}

local holdAnimation = Instance.new("Animation")
holdAnimation.AnimationId = Animations.Hold
local fireAnimation = Instance.new("Animation")
fireAnimation.AnimationId = Animations.Fire

-- Never keep a track between steps: a rollback can replace it. Look it up each step.
local function getTrack(animator: Animator, animation: Animation, priority: Enum.AnimationPriority?): AnimationTrack
	local track = animator:GetTrackByAnimationId(animation.AnimationId)
	if track == nil then
		track = animator:LoadAnimation(animation)
		if priority then
			track.Priority = priority
		end
	end
	return track
end

local function simulateFire(humanoid: Humanoid, root: BasePart, context: Instance, animator: Animator)
	local fireAction = context:FindFirstChild("FireAction") :: InputAction?
	local aimAction = context:FindFirstChild("AimAction") :: InputAction?
	if fireAction == nil or aimAction == nil then return end

	-- 1. Read input and state.
	local held = fireAction:GetState() == true
	local wasHeld = root:GetAttribute("FireWasHeld") == true
	local readyAt = root:GetAttribute("FireReadyAt") or 0
	local shots = root:GetAttribute("ShotCount") or 0
	local now = time()

	-- 2. Decide. One shot per click, only when alive, the cooldown has passed and a match is being played.
	if held and not wasHeld and now >= readyAt and humanoid.Health > 0 and not Round.frozen() then
		local aim = aimAction:GetState()
		if Validate.direction(aim) then
			readyAt = now + Combat.FireCooldown
			shots += 1
			root:SetAttribute("ShotDirection", (aim :: Vector3).Unit)
			if Animations.Fire ~= "" and not RunService:IsResimulating() then
				getTrack(animator, fireAnimation, Enum.AnimationPriority.Action3):Play(0)
			end
		end
	end

	-- 3. Write every changed value back.
	root:SetAttribute("FireWasHeld", held)
	root:SetAttribute("FireReadyAt", readyAt)
	root:SetAttribute("ShotCount", shots)
end

function group.SimulatePlayer(_player: Player, humanoid: Humanoid, root: BasePart, context: Instance, _deltaTime: number)
	local character = root.Parent
	-- RevolverService attaches the revolver on spawn; nothing to hold or fire until it's there.
	if character == nil or character:FindFirstChild("Revolver") == nil then return end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then return end

	if Animations.Hold ~= "" then
		local hold = getTrack(animator, holdAnimation)
		if not hold.IsPlaying then
			hold:Play()
		end
	end
	simulateFire(humanoid, root, context, animator)
end

return group
