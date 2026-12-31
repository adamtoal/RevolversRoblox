--!strict
-- Client entry point: starts every module in Controllers.
-- A controller is a ModuleScript returning a table; if it has start(), that runs in its own thread.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- In a live server scripts run before everything has arrived (Studio waits, so it never shows there): menus missed their titles and
-- portraits could copy half a character. The loading screen (First/Start) waits for the same.
if not game:IsLoaded() then game.Loaded:Wait() end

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
