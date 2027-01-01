--!strict
-- The desk with the idea box in the saloon (Workspace.Lobby.IdeaDesk): walk up to it, press E (controller Y, or tap the hint) and Roblox's own feedback
-- window opens. Roblox filters the text and allows one message a day; only the developers can read them, at Creator Dashboard > Audience > Feedback.
-- That window does not open in Studio, nor for the owner of the game. Drives the hand-built StarterGui.IdeaHint; the keys are on IdeaDesk.Block.Prompt.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript) :: any

local LOOK_EVERY = 0.2 -- seconds between looking whether a menu is open

local IdeaController = {}

local asking = false

local function ask()
	if asking or MenuController.isOpen() then return end
	asking = true
	local ok, problem = pcall(function() (SocialService :: any):PromptFeedbackSubmissionAsync() end)
	asking = false
	if not ok then warn(`[Ideas] The feedback window didn't open: {problem}`) end
end

function IdeaController.start()
	local hint = (Players.LocalPlayer :: any):WaitForChild("PlayerGui"):WaitForChild("IdeaHint")
	local block = Workspace:WaitForChild("Lobby"):WaitForChild("IdeaDesk"):WaitForChild("Block")
	local prompt = block:WaitForChild("Prompt") :: ProximityPrompt
	local spot = block:WaitForChild("Hint") :: Attachment -- where the hint is, above the box
	local near = false

	local function write()
		local input = UserInputService.PreferredInput
		hint.Pill.Label.Text = if input == Enum.PreferredInput.Touch then "Tap to share an idea"
			elseif input == Enum.PreferredInput.Gamepad then "Press Y to share an idea"
			else `Press {prompt.KeyboardKeyCode.Name} to share an idea`
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(write)
	write()

	prompt.PromptShown:Connect(function() near = true end)
	prompt.PromptHidden:Connect(function() near = false end)
	RunService:BindToRenderStep("IdeaHint", Enum.RenderPriority.Last.Value, function()
		local at, onScreen = (Workspace.CurrentCamera :: Camera):WorldToViewportPoint(spot.WorldPosition)
		hint.Pill.Visible = near and onScreen
		if hint.Pill.Visible then hint.Pill.Position = UDim2.fromOffset(at.X, at.Y) end
	end)
	prompt.Triggered:Connect(ask)
	hint.Pill.Activated:Connect(ask)
	while true do
		prompt.Enabled = not asking and not MenuController.isOpen()
		task.wait(LOOK_EVERY)
	end
end

return IdeaController
