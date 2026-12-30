--!strict
-- Waits until Roblox's own purchase window is gone: what was bought arrives while it still covers the screen.
-- ShopService keeps the attribute RobuxWindow on while it is open. Returns at once when there is none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any
local player = Players.LocalPlayer

return function()
	if not player:GetAttribute("RobuxWindow") then return end
	local from = os.clock()
	while player:GetAttribute("RobuxWindow") and os.clock() - from < Config.RobuxLongest do task.wait() end
	task.wait(Config.RobuxAfter)
end
