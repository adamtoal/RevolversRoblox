--!strict
-- How buttons feel, for every button built with a Top frame that has a Shade: hover lifts it, pressing sinks it onto its lower edge,
-- and each time it is a jelly, a heavy piece of wood or a spark (Config/UiMotion).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any
local Juice = require(script.Parent:WaitForChild("Juice") :: ModuleScript) :: any

local INFO = TweenInfo.new(0.08)
local STYLES = { "Jelly", "Heavy", "Spark" }

return function(button: any, onActivated: () -> ()): (number) -> ()
	local top, shade = button.Top :: Frame, button.Top.Shade :: Frame
	local spring, style = Juice.spring(top), "Jelly"
	local over = false

	local function take()
		style = Juice.pick("Button", STYLES)
		spring.stiff, spring.damp = Config.Buttons[style].Stiff, Config.Buttons[style].Damp
	end
	local function look(y: number, flat: number, dark: number)
		spring.goal, spring.press = y, flat
		Juice.wake(spring)
		TweenService:Create(shade, INFO, { BackgroundTransparency = dark }):Play()
	end
	local function hover()
		take()
		over = true
		look(Config.Buttons[style].Hover, 0, 1)
		if style == "Spark" then Juice.sweep(top, 0.91) end
	end
	local function rest()
		over = false
		look(0, 0, 1)
	end
	take()
	button.MouseEnter:Connect(hover)
	button.MouseLeave:Connect(rest)
	button.SelectionGained:Connect(hover)
	button.SelectionLost:Connect(rest)
	button.MouseButton1Down:Connect(function() look(Config.Buttons[style].Press, Config.Buttons[style].Squash, Config.ShadePressed) end)
	button.MouseButton1Up:Connect(function() look(if over then Config.Buttons[style].Hover else 0, 0, 1) end)
	button.Activated:Connect(function()
		spring.fv += Config.Kick * Config.Buttons[style].Squash -- also for a controller, which has no mouse button
		rest() -- a button that closes its own menu never hears that the mouse left
		if style == "Heavy" then Juice.dust(button) elseif style == "Spark" then Juice.stars(button) end
		onActivated()
		take()
	end)
	return function(hard: number) -- wobbles by itself
		if over then return end
		spring.fv += hard
		Juice.wake(spring)
	end
end
