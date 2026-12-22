--!strict
-- Client entry point: starts every module in Controllers.
-- A controller is a ModuleScript returning a table; if it has start(), that runs in its own thread.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
require(Shared:WaitForChild("Remotes") :: ModuleScript)

for _, module in script.Parent:WaitForChild("Controllers"):GetChildren() do
	if module:IsA("ModuleScript") then
		local controller = require(module) :: any
		if type(controller) == "table" and type(controller.start) == "function" then
			task.spawn(controller.start)
		end
	end
end

print("[Client] started")
