--!strict
-- Says which key inspects the gun (UI: adamtoal). Drives the hand-built StarterGui.InspectHint; the look lives there.
-- It waits until the gun has finished flicking around after a spawn: before that the key does nothing. A shot or an inspect ends it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hints = require(Shared:WaitForChild("Config"):WaitForChild("Hints") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)

local FADE = TweenInfo.new(Hints.Fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local player = Players.LocalPlayer
local pill: any
local shown = 0
local inspected = false

local InspectHintController = {}

local function fade(transparency: number)
	TweenService:Create(pill, FADE, { GroupTransparency = transparency }):Play()
end

local function writeKey()
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	pill.Key.Visible, pill.Picture.Visible = not gamepad, gamepad
	if gamepad then pill.Picture.Image = UserInputService:GetImageForKeyCode(Enum.KeyCode.ButtonX) end
end

local function onCharacter(character: Model)
	if inspected or shown >= Hints.InspectTimes then return end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil then return end
	root:GetAttributeChangedSignal("InspectMove"):Once(function() inspected = true end)
	local function over(): boolean
		return inspected or player.Character ~= character or humanoid.Health <= 0 or root:GetAttribute("FireAnimationEnds") ~= nil
	end
	local function ready(): boolean
		local ends = root:GetAttribute("ShowOffEnds") :: number?
		return character:GetAttribute("Armed") == true and ends ~= nil and time() >= ends and not Round.frozen()
	end
	while not ready() do
		if over() then return end
		task.wait(0.1)
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then return end -- no key to press
	shown += 1
	fade(0)
	local began = os.clock()
	while os.clock() - began < Hints.InspectTime and not over() do task.wait() end
	fade(1)
end

function InspectHintController.start()
	pill = player:WaitForChild("PlayerGui"):WaitForChild("InspectHint"):WaitForChild("Pill")
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(writeKey)
	writeKey()
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then onCharacter(player.Character) end
end

return InspectHintController
