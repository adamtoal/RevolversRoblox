--!strict
-- Hover lifts a button, pressing sinks it onto its lower edge. For every button built with a Top frame that has a Shade.

local TweenService = game:GetService("TweenService")

local INFO = TweenInfo.new(0.08)

return function(button: any, onActivated: () -> ())
	local top, shade = button.Top :: Frame, button.Top.Shade :: Frame
	local function look(y: number, dark: number)
		TweenService:Create(top, INFO, { Position = UDim2.fromScale(0, y) }):Play()
		TweenService:Create(shade, INFO, { BackgroundTransparency = dark }):Play()
	end
	button.MouseEnter:Connect(function() look(-0.03, 1) end)
	button.MouseLeave:Connect(function() look(0, 1) end)
	button.MouseButton1Down:Connect(function() look(0.07, 0.82) end)
	button.MouseButton1Up:Connect(function() look(0, 1) end)
	button.Activated:Connect(onActivated)
end
