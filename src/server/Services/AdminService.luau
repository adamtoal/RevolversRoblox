--!strict
-- Hands the admin menu (hand-built ServerStorage.AdminMenu) to the game's owner. Nobody else's device ever gets it.
-- What its buttons do is checked again by CaseService and BotService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local isAdmin = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Admin") :: ModuleScript)

local AdminService = {}

function AdminService.start()
	local function give(player: Player)
		if isAdmin(player) then ServerStorage:WaitForChild("AdminMenu"):Clone().Parent = player:WaitForChild("PlayerGui") end
	end
	Players.PlayerAdded:Connect(give)
	for _, player in Players:GetPlayers() do task.spawn(give, player) end
end

return AdminService
