--!strict
-- The graphics level of this device (Config/Graphics). Phones and tablets keep their own choice, which starts at Low,
-- so someone who plays on High at home still loads in on Low on their phone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Graphics") :: ModuleScript)
local PlayerSettings = require(script.Parent:WaitForChild("PlayerSettings") :: ModuleScript) :: any

-- Decided once: plugging in a controller or touching a laptop's screen later changes nothing.
local phone = UserInputService.PreferredInput == Enum.PreferredInput.Touch or UserInputService.TouchEnabled and not UserInputService.MouseEnabled

local Graphics = { Setting = if phone then "PhoneGraphics" else "Graphics" }

function Graphics.level(): Config.Level
	return Config.Levels[PlayerSettings.get(Graphics.Setting)]
end

return Graphics
