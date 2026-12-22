--!strict
-- Simulation group: player movement. Fixed running speed. In third person the character turns toward
-- where it walks (Roblox's normal behaviour); in first person it faces the camera, so the gun stays in view.
-- 1D adds double jump, roll and dodges. Runs inside the simulation: see the rules in Simulation/init.luau.

local Movement = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Movement") :: ModuleScript)
local Validate = require(script.Parent.Parent:WaitForChild("Validate") :: ModuleScript)

local group = {}

group.Actions = {
	-- Where shots go: the direction from the gun's muzzle to the aim point, sent by CameraController every frame.
	{ Name = "AimAction", Type = Enum.InputActionType.Direction3D, Scriptable = true },
	-- First person: the camera's look direction, which the character faces. Zero in third person, where
	-- the character turns toward where it walks. Kept apart from AimAction so the body doesn't turn when
	-- the aim point gets nearer or farther.
	{ Name = "FaceAction", Type = Enum.InputActionType.Direction3D, Scriptable = true },
}

local function simulateFacing(humanoid: Humanoid, root: BasePart, context: Instance)
	local faceAction = context:FindFirstChild("FaceAction") :: InputAction?
	local face = if faceAction then faceAction:GetState() else nil
	local faceCamera = Validate.direction(face) -- zero or invalid: don't face
	-- Roblox's own turn-toward-walking, only when not facing the camera. Set inside the simulation:
	-- writes from outside it get reset on predicted characters.
	if humanoid.AutoRotate == faceCamera then
		humanoid.AutoRotate = not faceCamera
	end
	if not faceCamera or humanoid.Health <= 0 then return end

	local look = face :: Vector3
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then return end -- looking straight up/down: keep the current facing
	root.CFrame = CFrame.lookAlong(root.Position, flat)
end

function group.SimulatePlayer(_player: Player, humanoid: Humanoid, root: BasePart, context: Instance, _deltaTime: number)
	-- WalkSpeed is a predicted Humanoid property, so no attribute is needed. Set every step so nothing
	-- (a client exploit, another script) can keep a different speed.
	if humanoid.WalkSpeed ~= Movement.WalkSpeed then
		humanoid.WalkSpeed = Movement.WalkSpeed
	end
	simulateFacing(humanoid, root, context)
end

return group
