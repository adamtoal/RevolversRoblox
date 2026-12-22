--!strict
-- Simulation group: player movement. Fixed running speed, and the character faces where the player aims.
-- 1D adds double jump, roll and dodges. Runs inside the simulation: see the rules in Simulation/init.luau.

local Movement = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Movement") :: ModuleScript)

local group = {}

group.Actions = {
	-- The camera's look direction, sent by CameraController every frame. 1C uses it for shooting too.
	{ Name = "AimAction", Type = Enum.InputActionType.Direction3D, Scriptable = true },
}

-- Clients control this value: only accept a real, roughly unit-length direction.
local function validAim(v: Vector3): boolean
	local m = v.Magnitude
	return m == m and m > 0.9 and m < 1.1 -- m == m is false for NaN; rejects zero, infinity, huge values
end

local function simulateFacing(humanoid: Humanoid, root: BasePart, context: Instance)
	local action = context:FindFirstChild("AimAction") :: InputAction?
	if action == nil or humanoid.Health <= 0 then return end
	local aim = action:GetState() :: Vector3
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
	-- The simulation turns the character, so Roblox's own turn-toward-movement must stay off.
	-- Set here, not outside: writes from outside the simulation get reset on predicted characters.
	if humanoid.AutoRotate then
		humanoid.AutoRotate = false
	end
	simulateFacing(humanoid, root, context)
end

return group
