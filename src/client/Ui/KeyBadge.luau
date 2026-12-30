--!strict
-- The key that does the same as a top bar button, in a small white circle on its corner (StarterGui.Hud.Templates.KeyBadge).
-- Only while the player uses a keyboard.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Utility = require(script.Parent.Parent:WaitForChild("Packages"):WaitForChild("TopbarPlus"):WaitForChild("Utility") :: ModuleScript) :: any

return function(icon: any, key: Enum.KeyCode)
	local badge = (Players.LocalPlayer :: any):WaitForChild("PlayerGui"):WaitForChild("Hud"):WaitForChild("Templates"):WaitForChild("KeyBadge"):Clone()
	badge.Label.Text = key.Name
	badge.Visible, badge.Parent = true, icon.widget
	icon:clipOutside(badge) -- it sticks out of the button
	local function show()
		Utility.setVisible(badge, UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse, "KeyBadge")
	end
	icon.janitor:add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(show))
	show()
end
