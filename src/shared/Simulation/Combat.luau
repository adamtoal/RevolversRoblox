--!strict
-- Simulation group: revolver combat. Hold pose, firing input and the fire cooldown.
-- Runs inside the simulation: see the rules in Simulation/init.luau.
-- A shot only bumps the `ShotCount` attribute and records `ShotDirection`, and `ShotFromHead` (first person) for where it starts. Whether it hit anyone is
-- decided by the server only, outside the simulation (Server/Services/ShotService), because a kill
-- must never be predicted and then undone.

local RunService = game:GetService("RunService")

local Shared = script.Parent.Parent
local Animations = require(Shared:WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript)
local Combat = require(Shared:WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript)
local Revolver = require(Shared:WaitForChild("Revolver") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Validate = require(Shared:WaitForChild("Validate") :: ModuleScript)

local group = {}

group.Actions = {
	-- Scriptable: on a phone letting go of the button fires (TouchController).
	{ Name = "FireAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 }, Scriptable = true },
	{ Name = "InspectAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.F, Enum.KeyCode.ButtonX } },
}

local holdAnimation = Instance.new("Animation")
holdAnimation.AnimationId = Animations.Hold
local fireAnimation = Instance.new("Animation")
fireAnimation.AnimationId = Animations.Fire
local showOffAnimations: { [string]: Animation } = {}
for _, list in { Animations.Spawn, Animations.Inspect } do
	for _, move in list do
		local animation = Instance.new("Animation")
		animation.AnimationId = move.Id
		showOffAnimations[move.Id] = animation
	end
end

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

local COMMON = 0 -- inspects that any gun can get; they come first in the list
for _, move in Animations.Inspect do
	if move.Skin == nil then COMMON += 1 end
end

-- Which inspect comes next: the gun's own if it has one, else any but the last one. Worked out from the spawn and how many came before it, so the server and
-- the player's own device pick the same.
local function nextInspect(character: Instance, root: BasePart): number
	local last = root:GetAttribute("InspectMove") or 0
	local count = (root:GetAttribute("InspectCount") or 0) + 1
	root:SetAttribute("InspectCount", count)
	local revolver = character:FindFirstChild("Revolver")
	local skin = revolver and revolver:GetAttribute("Skin")
	for own = COMMON + 1, #Animations.Inspect do
		if Animations.Inspect[own].Skin == skin then return own end
	end
	if last > COMMON then last = 0 end
	local seed = (character:GetAttribute("SpawnIndex") or 0) * 1000 + count * 10 + (character:GetAttribute("SpawnMove") or 0)
	local index = Random.new(seed):NextInteger(1, COMMON - (if last > 0 then 1 else 0))
	return if last > 0 and index >= last then index + 1 else index
end

-- Showing off the gun: after a spawn, with the move SpawnService picked, and when the player inspects it. Only for looks: it
-- never delays anything, a shot or a roll ends it, and shots don't start from the moving gun meanwhile (Revolver.origin).
local function simulateShowOff(character: Instance, humanoid: Humanoid, root: BasePart, context: Instance, animator: Animator, shot: boolean)
	local now = time()
	local rolling = now < (root:GetAttribute("AbilityEndsAt") or 0)
	local endsAt = root:GetAttribute("ShowOffEnds")
	if endsAt == nil then
		if Round.loading() then return end -- ShowOffFrom comes with the start time
		local spawnMove = Animations.Spawn[character:GetAttribute("SpawnMove")]
		-- From a time the server set, never from `now`: a phone can lose ShowOffEnds again and again, and then the move would never get past its first frame.
		endsAt = if spawnMove then (character:GetAttribute("ShowOffFrom") or now) + Animations.SpawnLead + spawnMove.Length else now
	end

	-- Pressed right after a shot, it waits for the recoil to finish.
	local action = context:FindFirstChild("InspectAction") :: InputAction?
	local held = action ~= nil and action:GetState() == true
	local wanted = root:GetAttribute("InspectWanted") == true or (held and root:GetAttribute("InspectWasHeld") ~= true)
	if shot or rolling or now < endsAt or humanoid.Health <= 0 or Round.frozen() then
		wanted = false
	elseif wanted and now >= (root:GetAttribute("FireAnimationEnds") or 0) then
		wanted = false
		local index = nextInspect(character, root)
		root:SetAttribute("InspectMove", index)
		endsAt = now + Animations.Inspect[index].Length
	end

	local move = Revolver.showOffMove(character)
	if move and now < endsAt then
		local track = getTrack(animator, showOffAnimations[move.Id], Enum.AnimationPriority.Action2)
		if shot or rolling then
			endsAt = now
			track:Stop(if shot then 0 else 0.1)
		else
			local at = move.Length - (endsAt - now)
			if not track.IsPlaying then
				track:Play(0)
				track.TimePosition = math.max(0, at)
			end
			track:AdjustSpeed(if at < 0 then 0 else 1)
		end
	end
	root:SetAttribute("InspectWasHeld", held)
	root:SetAttribute("InspectWanted", wanted)
	root:SetAttribute("ShowOffEnds", endsAt)
end

local function simulateFire(humanoid: Humanoid, root: BasePart, context: Instance, animator: Animator)
	local fireAction = context:FindFirstChild("FireAction") :: InputAction?
	local aimAction = context:FindFirstChild("AimAction") :: InputAction?
	local faceAction = context:FindFirstChild("FaceCameraAction") :: InputAction? -- on = first person; bots have it on too (ShotService)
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
			root:SetAttribute("FireAnimationEnds", now + Combat.FireAnimationLength)
			root:SetAttribute("ShotDirection", (aim :: Vector3).Unit)
			root:SetAttribute("ShotFromHead", faceAction ~= nil and faceAction:GetState() == true)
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

function group.SimulatePlayer(_player: any, humanoid: Humanoid, root: BasePart, context: Instance, _deltaTime: number)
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
	local shots = root:GetAttribute("ShotCount")
	simulateFire(humanoid, root, context, animator)
	simulateShowOff(character, humanoid, root, context, animator, root:GetAttribute("ShotCount") ~= (shots or 0))
end

return group
