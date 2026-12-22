--!strict
-- Server entry point: creates the remotes, then starts every module in Services.
-- A service is a ModuleScript returning a table; if it has start(), that runs in its own thread.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
require(Shared:WaitForChild("Remotes") :: ModuleScript)

for _, module in script.Parent:WaitForChild("Services"):GetChildren() do
	if module:IsA("ModuleScript") then
		local service = require(module) :: any
		if type(service) == "table" and type(service.start) == "function" then
			task.spawn(service.start)
		end
	end
end

print("[Server] started")
