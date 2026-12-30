--!strict
-- Profiles (UI: adamtoal). In the saloon, whoever you point at lights up with "Double click to view profile"; that opens their profile:
-- how they look, level, wins, kills, best streak and most used guns. Drives the hand-built StarterGui.Profile and StarterGui.ProfileHint.
-- Everything shown is already on the player for everyone: attributes (ProgressService), Shared/Mastery and Settings.Trading (SettingsService).
-- Touch: double tap. Controller: look at them and press X.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Profiles = require(Shared:WaitForChild("Config"):WaitForChild("Profiles") :: ModuleScript)
local Progress = require(Shared.Config:WaitForChild("Progress") :: ModuleScript) :: any
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Owned = require(Shared:WaitForChild("Owned") :: ModuleScript)
local Ui = (script.Parent :: any).Parent:WaitForChild("Ui")
local CaseCards = require(Ui:WaitForChild("CaseCards") :: ModuleScript) :: any
local buttonFx = require(Ui:WaitForChild("ButtonFx") :: ModuleScript) :: any
local inLobby = require(Ui:WaitForChild("InLobby") :: ModuleScript) :: any
local lobbyScreen = require(Ui:WaitForChild("LobbyScreen") :: ModuleScript) :: any
local portrait = require(Ui:WaitForChild("Portrait") :: ModuleScript) :: any
local PartyController = require(script.Parent:WaitForChild("PartyController") :: ModuleScript) :: any
local TradeController = require(script.Parent:WaitForChild("TradeController") :: ModuleScript) :: any
local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript) :: any

local WAIST = 0.9 -- studs under the middle of the body, where the hint is
local POP = TweenInfo.new(0.18, Enum.EasingStyle.Back)
local IGNORE = { ProfileHint = true, Nameplates = true, Crosshair = true } -- screens that lie over people without covering them
local GAMEPAD, TOUCH = Enum.PreferredInput.Gamepad, Enum.PreferredInput.Touch

local ProfileController = {}

local me = Players.LocalPlayer
local gui: any, board: any, pill: any
local light: Highlight
local open: () -> boolean, close: () -> ()
local shown: Participants.Participant? = nil -- whose profile is open
local pointed: Participants.Participant? = nil -- who is lit up
local tapped: Participants.Participant? = nil -- the last one tapped, on a touch screen
local tappedAt, clickedAt = -math.huge, -math.huge
local clicked: Participants.Participant? = nil
local flags = 0
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

local function commas(n: number): string
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

---------------------------------------------------------------- the profile

local function say(text: string)
	local flag = board.Flag
	flags += 1
	local mine = flags
	flag.Label.Text, flag.Visible, flag.Scale.Scale = text, true, 0.8
	TweenService:Create(flag.Scale, POP, { Scale = 1 }):Play()
	task.delay(Profiles.FlagTime, function()
		if mine == flags then flag.Visible = false end
	end)
end

local function drawGuns(who: Participants.Participant): number
	for _, old in board.Guns:GetChildren() do
		if old.Name == "Gun" then old:Destroy() end
	end
	local total, used = 0, {} :: { IntValue }
	local folder = who:FindFirstChild("Mastery")
	for _, value in if folder then folder:GetChildren() else {} do
		total += value.Value
		local model = (ReplicatedStorage :: any).Assets.Revolvers:FindFirstChild(value.Name)
		local hidden = model and model:GetAttribute("Rarity") == "Secret" and not Owned.get(me, "Revolvers", value.Name) -- only its owners know of it
		if value.Value > 0 and model and not hidden then table.insert(used, value) end
	end
	table.sort(used, function(a, b) return if a.Value ~= b.Value then a.Value > b.Value else a.Name < b.Name end)
	board.Guns.None.Visible = #used == 0
	local template = gui.Templates.Gun
	for i = 1, math.min(#used, Profiles.Guns) do
		local model, kills = (ReplicatedStorage :: any).Assets.Revolvers[used[i].Name], used[i].Value
		local card = template:Clone()
		card.Position += UDim2.fromScale((i - 1) * template:GetAttribute("Step"), 0)
		card.UIGradient.Color = CaseCards.gradient(model:GetAttribute("Rarity") or "Common")
		card.Icon.Image, card.Label.Text = model:GetAttribute("Icon") or "", model:GetAttribute("DisplayName") or model.Name
		card.Kills.Text = if kills == 1 then "1 kill" else `{commas(kills)} kills`
		card.Visible, card.Parent = true, board.Guns
	end
	return total
end

function ProfileController.open(who: Participants.Participant)
	if not open() then return end
	shown = who
	board.Flag.Visible = false
	board.DisplayName.Text = Participants.displayName(who)
	board.UserName.Text = "@" .. if Participants.isBot(who) then Participants.displayName(who) else who.Name
	local level, tier = who:GetAttribute("Level") or 1, 1
	for i, from in Progress.LevelTiers do if level >= from then tier = i end end
	board.Level.Icon.Image = StarterGui.Scoreboard.Templates:GetAttribute("Level" .. tier)
	board.Level.Value.Text = commas(level)
	board.Wins.Value.Text, board.BestStreak.Value.Text = commas(who:GetAttribute("Wins") or 0), commas(who:GetAttribute("BestStreak") or 0)
	board.Kills.Value.Text = commas(drawGuns(who))
	portrait(board.Portrait.View, who)
end

local function trade()
	local who = shown
	if who == nil then return end
	if Participants.isBot(who) then say("This user has disabled trading") else TradeController.ask(who) end
end

---------------------------------------------------------------- pointing at someone

-- Something of the interface is under the mouse.
local function overUi(at: Vector2): boolean
	local inset = GuiService:GetGuiInset()
	for _, object in (me :: any).PlayerGui:GetGuiObjectsAtPosition(at.X - inset.X, at.Y - inset.Y) do
		local screen = object:FindFirstAncestorOfClass("ScreenGui")
		if screen == nil or IGNORE[screen.Name] then continue end
		if object:IsA("GuiButton") or object.BackgroundTransparency < 1 then return true end
	end
	return false
end

-- Whose body is at this spot of the screen, with nothing in front of it.
local function at(spot: Vector2): Participants.Participant?
	local camera = Workspace.CurrentCamera
	if camera == nil or not inLobby() or MenuController.isOpen() then return nil end
	local ray = camera:ViewportPointToRay(spot.X, spot.Y)
	rays.FilterDescendantsInstances = { me.Character :: any }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * Profiles.Range, rays)
	if hit == nil then return nil end
	for _, who in Participants.all() do
		local character = Participants.character(who)
		if who ~= me and character and hit.Instance:IsDescendantOf(character) then return who end
	end
	return nil
end

local function find(): Participants.Participant?
	local input = UserInputService.PreferredInput
	if input == TOUCH then
		return if os.clock() - tappedAt < Profiles.TapStays and inLobby() and not MenuController.isOpen() then tapped else nil
	elseif input == GAMEPAD then
		return at((Workspace.CurrentCamera :: Camera).ViewportSize / 2)
	end
	local mouse = UserInputService:GetMouseLocation()
	return if overUi(mouse) then nil else at(mouse)
end

local function writeHint()
	local input = UserInputService.PreferredInput
	pill.Label.Text = if input == TOUCH then "Double tap to view profile" elseif input == GAMEPAD then "Press X to view profile" else "Double click to view profile"
end

local function step()
	if shown and shown.Parent == nil then close() end -- they left
	if shown and not gui.Enabled then
		shown = nil
		board.Portrait.View:ClearAllChildren()
	end
	pointed = find()
	local character = pointed and Participants.character(pointed)
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	light.Adornee, light.Enabled = character, character ~= nil
	pill.Visible = false
	if root == nil then return end
	local spot, onScreen = (Workspace.CurrentCamera :: Camera):WorldToViewportPoint(root.Position - Vector3.yAxis * WAIST)
	pill.Visible, pill.Position = onScreen, UDim2.fromOffset(spot.X, spot.Y)
end

-- The second one on the same person opens their profile.
local function click(who: Participants.Participant?)
	local again = who ~= nil and who == clicked and os.clock() - clickedAt < Profiles.DoubleClick
	clicked, clickedAt = if again then nil else who, os.clock()
	if again and who then ProfileController.open(who) end
end

function ProfileController.start()
	local playerGui = me:WaitForChild("PlayerGui")
	gui, pill = playerGui:WaitForChild("Profile"), playerGui:WaitForChild("ProfileHint"):WaitForChild("Pill")
	board = gui:WaitForChild("Canvas"):WaitForChild("Board")
	gui:WaitForChild("Templates"):WaitForChild("Gun")
	open, close = lobbyScreen(gui, board.Trade)
	buttonFx(board.Close, function() close() end)
	buttonFx(board.Trade, trade)
	buttonFx(board.Party, function() if shown then PartyController.invite(shown) end end)
	TradeController.say = function(text: string): boolean -- over the profile while one is open
		if gui.Enabled then say(text) end
		return gui.Enabled
	end
	TradeController.opened = close

	light = Instance.new("Highlight")
	light.Name, light.Enabled, light.DepthMode = "ProfileLight", false, Enum.HighlightDepthMode.Occluded
	light.FillColor, light.FillTransparency, light.OutlineColor = Color3.new(1, 1, 1), 0.75, Color3.fromHex("fff3d0")
	light.Parent = Workspace

	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(writeHint)
	writeHint()
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then click(pointed) end
	end)
	UserInputService.TouchTapInWorld:Connect(function(spot: Vector2, processed: boolean)
		if processed then return end
		local inset = GuiService:GetGuiInset()
		tapped, tappedAt = at(spot + inset), os.clock()
		click(tapped)
	end)
	local context, action, binding = Instance.new("InputContext"), Instance.new("InputAction"), Instance.new("InputBinding")
	context.Name, action.Name, action.Type, binding.KeyCode = "ProfileKeys", "View", Enum.InputActionType.Bool, Enum.KeyCode.ButtonX
	binding.Parent, action.Parent, context.Parent = action, context, ReplicatedStorage
	action.Pressed:Connect(function()
		if pointed then ProfileController.open(pointed) end
	end)

	RunService:BindToRenderStep("Profile", Enum.RenderPriority.Last.Value, step)
end

return ProfileController
