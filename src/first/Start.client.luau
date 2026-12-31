--!strict
-- The first thing that runs when someone joins: our loading screen instead of Roblox's, until they stand in the saloon and it has loaded.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent:WaitForChild("Config") :: ModuleScript) :: any
local Downloads = require(script.Parent:WaitForChild("Downloads") :: ModuleScript) :: any
local LoadingScreen = require(script.Parent:WaitForChild("LoadingScreen") :: ModuleScript) :: any

local me = Players.LocalPlayer
local saloon = "Waiting" -- then "Loading", then "Ready"

-- What you see first: the saloon, everyone in it and the menus on screen. All of it is still to be downloaded on a first visit.
local function loadSaloon()
	saloon = "Loading"
	local playerGui = me:WaitForChild("PlayerGui")
	local screen = playerGui:WaitForChild("LoadingScreen") :: ScreenGui
	local function ready()
		saloon = "Ready"
		while screen.Enabled do task.wait() end -- first the way in, smoothly
		Downloads.open() -- everything else may start now
	end
	task.delay(Config.SaloonWait, ready)
	local first: { Instance } = {}
	local seen: { any } = { Workspace:FindFirstChild("Lobby") or false, playerGui:FindFirstChild("Hud") or false, playerGui:FindFirstChild("MapVote") or false }
	for _, model in Workspace:GetChildren() do -- you and whoever is there already
		if model:FindFirstChildOfClass("Humanoid") then table.insert(seen, model) end
	end
	for _, thing in seen do
		for _, part in if thing then thing:GetDescendants() else {} do
			-- Only what you can see: the sounds and animations would add half a second.
			if part:IsA("MeshPart") or part:IsA("Decal") or part:IsA("Clothing") or part:IsA("ImageLabel") or part:IsA("ImageButton") then table.insert(first, part) end
		end
	end
	ContentProvider:PreloadAsync(first)
	ready()
end

LoadingScreen.cover("Join", nil, function()
	local character = me.Character
	if saloon == "Waiting" and game:IsLoaded() and character ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil then
		task.spawn(loadSaloon)
	end
	return saloon == "Ready"
end)
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- Phones and tablets go on to a private server (Server/Services/ArrivalService), behind this same screen.
local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch or UserInputService.TouchEnabled and not UserInputService.MouseEnabled
local arrived = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Arrived") :: RemoteEvent
arrived:FireServer(touch)
local screen = me:WaitForChild("PlayerGui"):WaitForChild("LoadingScreen")
TeleportService:SetTeleportGui(screen:Clone())
