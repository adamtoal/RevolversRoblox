--!strict
-- Simulation group: player movement. Fixed running speed. In third person the character turns toward
-- where it walks (Roblox's normal behaviour); in first person it faces the camera, so the gun stays in view.
-- 1D adds double jump, roll and dodges. Runs inside the simulation: see the rules in Simulation/init.luau.

local Movement = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Movement") :: ModuleScript)

local group = {}

group.Actions = {
	-- Where the player aims (from the head), sent by CameraController every frame. 1C uses it for shooting.
	{ Name = "AimAction", Type = Enum.InputActionType.Direction3D, Scriptable = true },
	-- True in first person: face the aim direction instead of the walking direction.
	{ Name = "FaceAimAction", Type = Enum.InputActionType.Bool, Scriptable = true },
}

-- Clients control this value: only accept a real, roughly unit-length direction.
local function validAim(v: Vector3): boolean
	local m = v.Magnitude
	return m == m and m > 0.9 and m < 1.1 -- m == m is false for NaN; rejects zero, infinity, huge values
end

local function simulateFacing(humanoid: Humanoid, root: BasePart, context: Instance)
	local faceAction = context:FindFirstChild("FaceAimAction") :: InputAction?
	local faceAim = faceAction ~= nil and faceAction:GetState() == true
	-- Roblox's own turn-toward-walking, only when not facing the aim. Set inside the simulation:
	-- writes from outside it get reset on predicted characters.
	if humanoid.AutoRotate == faceAim then
		humanoid.AutoRotate = not faceAim
	end
	if not faceAim or humanoid.Health <= 0 then return end

	local aimAction = context:FindFirstChild("AimAction") :: InputAction?
	if aimAction == nil then return end
	local aim = aimAction:GetState() :: Vector3
	if not validAim(aim) then return end
	local flat = Vector3.new(aim.X, 0, aim.Z)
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
