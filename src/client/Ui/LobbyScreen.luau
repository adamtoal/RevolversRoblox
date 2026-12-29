--!strict
-- Opens and closes a full-screen menu of the lobby (bounties, medal case): hides the HUD, blurs the saloon, swallows the game's keys,
-- and closes by itself when a match begins. `first` is what a controller starts on. Returns open and close.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local inLobby = require(script.Parent:WaitForChild("InLobby") :: ModuleScript) :: any

local HIDE = { "Hud", "Scoreboard", "MapVote", "Nameplates" }
local BLUR = 18
local K = Enum.KeyCode
local BLOCK = { K.W, K.A, K.S, K.D, K.Up, K.Down, K.Left, K.Right, K.Space, K.LeftControl, K.LeftShift, K.Q, K.E, K.C, K.L, K.K, K.N, K.V, K.MouseLeftButton, K.ButtonR2, K.ButtonL2 }

return function(gui: any, first: GuiObject, everyFrame: (() -> ())?): (() -> boolean, () -> ())
	local hidden: { ScreenGui } = {}
	local blur = Instance.new("BlurEffect")
	blur.Name, blur.Size, blur.Enabled, blur.Parent = gui.Name .. "Blur", BLUR, false, Lighting
	local input = Instance.new("InputContext")
	input.Name, input.Priority, input.Sink, input.Enabled = gui.Name .. "Menu", 5050, true, false

	local function set(open: boolean)
		gui.Enabled, input.Enabled, blur.Enabled = open, open, open
		GuiService.TouchControlsEnabled = not open
		GuiService.SelectedObject = if open and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then first else nil
		if not open then
			for _, other in hidden do other.Enabled = true end
			table.clear(hidden)
		end
	end
	-- True when it opened just now.
	local function open(): boolean
		if gui.Enabled or not inLobby() then return false end
		set(true)
		return true
	end
	local function close()
		if gui.Enabled then set(false) end
	end

	local function action(name: string, keys: { Enum.KeyCode }): InputAction
		local new = Instance.new("InputAction")
		new.Name, new.Type = name, Enum.InputActionType.Bool
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode, binding.Parent = key, new
		end
		new.Parent = input
		return new
	end
	action("Block", BLOCK)
	action("Close", { K.ButtonB }).Pressed:Connect(close)
	input.Parent = ReplicatedStorage

	RunService:BindToRenderStep(gui.Name, Enum.RenderPriority.Camera.Value + 3, function()
		if not gui.Enabled then return end
		if not inLobby() then
			close()
			return
		end
		for _, name in HIDE do
			local other = (Players.LocalPlayer :: any).PlayerGui:FindFirstChild(name)
			if other and other:IsA("ScreenGui") and other.Enabled then
				other.Enabled = false
				if not table.find(hidden, other) then table.insert(hidden, other) end
			end
		end
		UserInputService.MouseBehavior, UserInputService.MouseIconEnabled = Enum.MouseBehavior.Default, true
		if everyFrame then everyFrame() end
	end)
	return open, close
end
