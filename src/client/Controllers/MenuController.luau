--!strict
-- Tells the server whether a menu is open, so a match never pulls anyone out of one (SpawnService).
-- Every menu has an InputContext in ReplicatedStorage that is on while it is open, with a name that ends in "Menu".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript)

local SETTLE = 0.25 -- seconds without a menu that count as closed: going from one to the next isn't

local MenuController = {}

function MenuController.isOpen(): boolean
	for _, context in ReplicatedStorage:GetChildren() do
		if context:IsA("InputContext") and context.Enabled and context.Name:sub(-4) == "Menu" then return true end
	end
	return false
end

function MenuController.start()
	local remote = Remotes.get("InMenu")
	local told, openAt = false, -math.huge
	RunService.Heartbeat:Connect(function()
		if MenuController.isOpen() then openAt = os.clock() end
		local open = os.clock() - openAt < SETTLE
		if open == told then return end
		told = open
		remote:FireServer(open)
	end)
end

return MenuController
