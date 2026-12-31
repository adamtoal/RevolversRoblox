--!strict
-- Finding the revolver on a character (attached by RevolverService, see docs/ASSETS.md) and where its
-- shots go. Used by the server (ShotService, which decides hits) and the client (matching visuals).

local Workspace = game:GetService("Workspace")

local Animations = require(script.Parent:WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript)

local Revolver = {}

-- The Hold animation's arm (degrees up at the shoulder, elbow and wrist).
local HOLD = { RightUpperArm = 65, RightLowerArm = 36, RightHand = -6 }
local ARM = {
	{ "RightUpperArm", "UpperTorso", "RightShoulderRigAttachment" },
	{ "RightLowerArm", "RightUpperArm", "RightElbowRigAttachment" },
	{ "RightHand", "RightLowerArm", "RightWristRigAttachment" },
}
local SHOW_OFF_SETTLE = 0.1 -- seconds after showing the gun off before the gun's real position counts again

-- Where the Hold pose puts the arm parts and the gun's Frame, relative to the UpperTorso.
function Revolver.held(character: Model): { [string]: CFrame }?
	local pose: { [string]: CFrame } = { UpperTorso = CFrame.identity }
	for _, joint in ARM do
		local parent, part = character:FindFirstChild(joint[2]), character:FindFirstChild(joint[1])
		local from = parent and parent:FindFirstChild(joint[3]) :: Attachment?
		local to = part and part:FindFirstChild(joint[3]) :: Attachment?
		if from == nil or to == nil then return nil end
		pose[joint[1]] = pose[joint[2]] * from.CFrame * CFrame.Angles(math.rad(HOLD[joint[1]]), 0, 0) * to.CFrame:Inverse()
	end
	local hand, revolver = character:FindFirstChild("RightHand"), character:FindFirstChild("Revolver")
	local frame = revolver and revolver:FindFirstChild("Frame")
	local grip = hand and hand:FindFirstChild("RightGripAttachment") :: Attachment?
	local gunGrip = frame and frame:FindFirstChild("Grip") :: Attachment?
	if grip == nil or gunGrip == nil then return nil end
	pose.Frame = pose.RightHand * grip.CFrame * gunGrip.CFrame:Inverse()
	return pose
end

-- The move the gun is, or was last, shown off with: an inspect, or the one from the spawn.
function Revolver.showOffMove(character: Instance): { Name: string, Id: string, Length: number }?
	local root = character:FindFirstChild("HumanoidRootPart")
	local inspect = root and root:GetAttribute("InspectMove")
	return if inspect then Animations.Inspect[inspect] else Animations.Spawn[character:GetAttribute("SpawnMove")]
end

-- Is the gun being spun or tossed, after a spawn or to inspect it (Simulation/Combat)?
function Revolver.showingOff(character: Model, settle: number?): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	local endsAt = root and root:GetAttribute("ShowOffEnds")
	return typeof(endsAt) == "number" and time() < endsAt + (settle or 0)
end

-- Where a shot starts right now: the barrel's tip, or where it would be if the gun is just being shown
-- off or still moving after the last shot (a kill makes it ready at once), so a shot in the middle of a spin goes exactly where it always does.
function Revolver.origin(character: Model?): Vector3?
	local muzzle = Revolver.muzzle(character)
	if character == nil or muzzle == nil then return nil end
	local root = character:FindFirstChild("HumanoidRootPart")
	local firing = root and root:GetAttribute("FireAnimationEnds")
	if Revolver.showingOff(character, SHOW_OFF_SETTLE) or (typeof(firing) == "number" and time() < firing) then
		local torso = character:FindFirstChild("UpperTorso") :: BasePart?
		local held = Revolver.held(character)
		if torso and held then return (torso.CFrame * held.Frame * muzzle.CFrame).Position end
	end
	return muzzle.WorldPosition
end

-- The barrel's tip: where shots start.
function Revolver.muzzle(character: Model?): Attachment?
	local revolver = character and character:FindFirstChild("Revolver")
	local frame = revolver and revolver:FindFirstChild("Frame")
	return frame and frame:FindFirstChild("Muzzle") :: Attachment?
end

-- Casts a shot: from `from` (the muzzle, or the eyes in first person) along `direction`, up to `range`. If the gun is clipping into something
-- (a wall or corner between the body and the muzzle), the shot hits that surface instead.
-- `params` must already exclude the shooter. Third result: true if the gun was clipping into something.
function Revolver.cast(character: Model, from: Vector3?, direction: Vector3, range: number, params: RaycastParams): (Vector3?, RaycastResult?, boolean)
	local origin = from
	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	if origin == nil or torso == nil then return nil, nil, false end

	local clipped = Workspace:Raycast(torso.Position, origin - torso.Position, params)
	if clipped then
		return clipped.Position, clipped, true
	end
	local result = Workspace:Raycast(origin, direction * range, params)
	return if result then result.Position else origin + direction * range, result, false
end

return Revolver
