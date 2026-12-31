--!strict
-- The list of keys at the bottom left in a match (ControlsController). Rows are in StarterGui.Controls, by these names.
-- It only shows keys: what they do is set in Simulation/Combat, Simulation/PlayerMovement, Config/Camera and MatchBoardController.

local Camera = require(script.Parent:WaitForChild("Camera") :: ModuleScript) :: any

return table.freeze({
	Keyboard = { Shoot = Enum.KeyCode.MouseLeftButton, Jump = Enum.KeyCode.Space, View = Camera.ToggleKey, Inspect = Enum.KeyCode.F, Board = Enum.KeyCode.Tab } :: { [string]: Enum.KeyCode }, -- Roll: the player's own key, from the settings
	Gamepad = {
		Shoot = Enum.KeyCode.ButtonR2, Jump = Enum.KeyCode.ButtonA, Roll = Enum.KeyCode.ButtonB,
		View = Camera.ToggleGamepadKey, Inspect = Enum.KeyCode.ButtonX, Board = Enum.KeyCode.ButtonL1,
	} :: { [string]: Enum.KeyCode },
	RollNames = { LeftControl = "Ctrl", LeftShift = "Shift", LeftAlt = "Alt", CapsLock = "Caps", MouseMiddleButton = "Wheel" } :: { [string]: string }, -- short, to fit; other keys are called what they are
	ScreenHeight = 879, -- the list was drawn on a screen this high; it grows and shrinks with it
	LabelAt = { Keyboard = 118, Gamepad = 74 }, -- where the words start, on that screen
	Sink = 3, -- how far a pressed key goes down, on that screen
	Press = 0.07, -- seconds
	Pressed = Color3.fromHex("ffcb45"),
})
