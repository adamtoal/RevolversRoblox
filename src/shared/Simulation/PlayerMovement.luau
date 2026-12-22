--!strict
-- Simulation group: player movement. 1A: fixed running speed. 1D adds double jump, roll and dodges.
-- Runs inside the simulation: see the rules at the top of Simulation/init.luau.

local Movement = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Movement") :: ModuleScript)

local group = {}

group.Actions = {}

function group.SimulatePlayer(_player: Player, humanoid: Humanoid, _root: BasePart, _context: Instance, _deltaTime: number)
	-- WalkSpeed is a predicted Humanoid property, so no attribute is needed. Set every step so nothing
	-- (a client exploit, another script) can keep a different speed.
	if humanoid.WalkSpeed ~= Movement.WalkSpeed then
		humanoid.WalkSpeed = Movement.WalkSpeed
	end
end

return group
