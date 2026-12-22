--!strict
-- Kill feedback for the local player: a hit marker and "You eliminated X" when they get a kill,
-- "Eliminated by X" when they're eliminated. Placeholder text until the UI owner designs it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript)
local CrosshairController = require(script.Parent:WaitForChild("CrosshairController") :: ModuleScript)

local MESSAGE_TIME = 2.5

local player = Players.LocalPlayer

local KillFeedbackController = {}

function KillFeedbackController.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "KillFeedback"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.62)
	label.Size = UDim2.fromOffset(500, 36)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 26
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = ""
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local shownAt = 0
	local function show(text: string, color: Color3)
		label.Text = text
		label.TextColor3 = color
		local at = os.clock()
		shownAt = at
		task.delay(MESSAGE_TIME, function()
			if shownAt == at then
				label.Text = ""
			end
		end)
	end

	Remotes.get("Eliminated").OnClientEvent:Connect(function(killer: Player, victim: Player)
		if killer == player then
			CrosshairController.hitMarker()
			show(`You eliminated {victim.DisplayName}`, Color3.new(1, 1, 1))
		elseif victim == player then
			show(`Eliminated by {killer.DisplayName}`, Color3.fromRGB(255, 90, 90))
		end
	end)
end

return KillFeedbackController
