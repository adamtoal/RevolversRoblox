--!strict
-- The map vote sign (UI: adamtoal). Drives the hand-built StarterGui.MapVote; the look lives there.
-- Reads what MapService and RoundService publish on ReplicatedStorage.Round: MapOption1.., MapVotes1.., State, EndsAt.
-- Sends a map's name on the MapVote remote; the server decides what counts.
-- A map's picture and shown name are attributes (Icon, DisplayName) on Assets.MapCards.<MapName>; both are optional.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local LobbyRewardsController = require(script.Parent:WaitForChild("LobbyRewardsController") :: ModuleScript) :: any
local buttonFx = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any

local progressBar = require(script.Parent.Parent.Ui:WaitForChild("ProgressBar") :: ModuleScript) :: any

local MAX_CARDS = 3 -- the board has room for three
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
local TOGGLE_KEY = Enum.KeyCode.N -- shows or hides the sign; the mouse is locked in first person
local VOTE_GAP = 0.3 -- seconds between votes, just over the server's own limit (Match.MapVoteCooldown)
local BESIDE, SMALLEST = 0.015, 0.75 -- of the screen height: between the sign and what stands beside it; how small the sign may get for that
local PHONE_HEIGHT, PHONE_SCALE = 560, 1.35 -- a bigger sign on small screens, so it stays readable
local HIDDEN = UDim2.fromScale(0.5, -0.9)
local LEADING = ColorSequence.new(Color3.fromHex("ffcf55"), Color3.fromHex("f0a11d"))
local TRAILING = ColorSequence.new(Color3.fromHex("5cc8ff"), Color3.fromHex("1b86ea"))

local MapVoteController = {}

local round: any, gui: any, sign: any, board: any, loadoutMenu: any
local remote: RemoteEvent
local input: InputContext
local cards: { any } = {}
local offered = "" -- the maps on the cards, to notice a new vote
local myVote: string? = nil
local votedAt = -math.huge
local shown = false
local moving: { Tween } = {}

local function options(): { string }
	local names = {}
	if Players.LocalPlayer.Team == nil or Players.LocalPlayer:GetAttribute("SittingOut") then return names end -- not in the match
	for i = 1, MAX_CARDS do
		local name = round:GetAttribute(`MapOption{i}`)
		if type(name) ~= "string" then break end
		table.insert(names, name)
	end
	return names
end

local function setShown(show: boolean)
	if show == shown then return end
	shown = show
	for _, tween in moving do tween:Cancel() end
	table.clear(moving)
	local function play(time: number, style: Enum.EasingStyle, direction: Enum.EasingDirection, goal: { [string]: any })
		local tween = TweenService:Create(sign, TweenInfo.new(time, style, direction), goal)
		table.insert(moving, tween)
		tween:Play()
		return tween
	end
	if show then
		sign.Visible, sign.Position = true, HIDDEN
		play(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Position = UDim2.fromScale(0.5, 0.5) })
	else
		play(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Position = HIDDEN }).Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed then sign.Visible = false end
		end)
	end
end

local function vote(name: string)
	if name == myVote or os.clock() - votedAt < VOTE_GAP then return end
	myVote, votedAt = name, os.clock()
	remote:FireServer(name)
end

local function buildCards(names: { string })
	for _, card in cards do card:Destroy() end
	table.clear(cards)
	local template = gui.Templates.MapCard
	local width, gap = template.Size.X.Scale, template:GetAttribute("Gap") :: number
	local left = 0.5 - (#names * width + (#names - 1) * gap) / 2
	local info = ReplicatedStorage.Assets:FindFirstChild("MapCards")
	for i, name in names do
		local card = template:Clone()
		local map, mode = Round.readOption(name)
		local about = info and info:FindFirstChild(map)
		card.Name, card.Visible = name, true
		card.Position = UDim2.fromScale(left + (i - 1) * (width + gap), template:GetAttribute("Down"))
		card.Label.Text = about and about:GetAttribute("DisplayName") or map
		card.Picture.Image = about and about:GetAttribute("Icon") or "" -- without one, the sunset behind it shows
		for _, tag in card.Modes:GetChildren() do tag.Visible = tag.Name == mode end
		card.Key.Label.Text = tostring(i)
		card.Activated:Connect(function() vote(name) MapVoteController.refresh() end)
		card.Parent = board
		cards[i] = card
	end
end

function MapVoteController.refresh()
	local names = options()
	local key = table.concat(names, "\n")
	local isNew = key ~= offered
	if isNew then
		offered, myVote = key, nil
		if #names > 0 then buildCards(names) end -- when a vote closes, the old cards leave with the sign
		setShown(#names > 0 and not LobbyRewardsController.busy()) -- what was earned comes first
	end
	input.Enabled = shown
	if #names == 0 then return end

	local counts, total, best = {}, 0, 0
	for i = 1, #names do
		counts[i] = round:GetAttribute(`MapVotes{i}`) or 0
		total += counts[i]
		best = math.max(best, counts[i])
	end
	local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	for i, card in cards do
		local n, mine = counts[i], names[i] == myVote
		card.Bar.Label.Text = `{n} {if n == 1 then "vote" else "votes"}`
		card.Bar.Fill.UIGradient.Color = if n == best then LEADING else TRAILING
		progressBar(card.Bar.Fill, n / math.max(total, 1), 0.25)
		card.Check.Visible, card.Ring.Visible, card.Key.Visible = mine, mine, keyboard
		local y = card:GetAttribute(if mine then "Up" else "Down")
		TweenService:Create(card, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Position = UDim2.fromScale(card.Position.X.Scale, y) }):Play()
	end
end

-- Puts the sign away, like its own X; Play brings it back (HudController).
function MapVoteController.hide()
	setShown(false)
	MapVoteController.refresh()
end

-- A vote is on for this player and its sign is away.
function MapVoteController.away(): boolean
	return not shown and #options() > 0
end

function MapVoteController.open()
	if #options() == 0 then return end
	setShown(true)
	MapVoteController.refresh()
end

-- Runs after CameraController, which hides the mouse (the crosshair is the cursor) and locks it in first person.
local function render()
	if not shown or not gui.Enabled then return end
	local at, corner, size = UserInputService:GetMouseLocation(), board.AbsolutePosition - gui.Root.AbsolutePosition, board.AbsoluteSize
	local over = at.X > corner.X and at.Y > corner.Y and at.X < corner.X + size.X and at.Y < corner.Y + size.Y
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		over = true
	end
	if over then UserInputService.MouseIconEnabled = true end
end

local function updateTimer()
	if offered == "" then return end
	local seconds = if round:GetAttribute("State") == "Countdown" then math.ceil((round:GetAttribute("EndsAt") or 0) - Workspace:GetServerTimeNow()) else nil
	board.Timer.Label.Text = if seconds then `Starts in <font color="#ffcf55">{math.max(seconds, 0)}</font>` else "Waiting for players"
end

function MapVoteController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("MapVote")
	sign = gui:WaitForChild("Root"):WaitForChild("Sign")
	board = sign:WaitForChild("Board")
	remote = Remotes.get("MapVote")
	round = ReplicatedStorage:WaitForChild("Round")

	local function show(on: boolean)
		setShown(on)
		MapVoteController.refresh()
	end
	local function newKey(context: InputContext, name: string, key: Enum.KeyCode, pressed: () -> ())
		local action, binding = Instance.new("InputAction"), Instance.new("InputBinding")
		action.Name, action.Type, binding.KeyCode = name, Enum.InputActionType.Bool, key
		binding.Parent, action.Parent = action, context
		action.Pressed:Connect(pressed)
	end
	input = Instance.new("InputContext")
	input.Name, input.Enabled = "MapVoteKeys", false
	for i, key in KEYS do
		newKey(input, `Vote{i}`, key, function()
			local name = options()[i]
			if name and gui.Enabled then
				vote(name)
				MapVoteController.refresh()
			end
		end)
	end
	input.Parent = ReplicatedStorage
	local toggle = Instance.new("InputContext")
	toggle.Name = "MapVoteToggle"
	newKey(toggle, "Toggle", TOGGLE_KEY, function()
		if #options() > 0 and gui.Enabled then show(not shown) end
	end)
	toggle.Parent = ReplicatedStorage

	buttonFx(board.Close, MapVoteController.hide)

	-- The daily quests (HudController) and the list of players stay beside the sign: it moves over and shrinks just enough to fit between them.
	local quests: any = playerGui:WaitForChild("Hud"):WaitForChild("Root"):WaitForChild("Quests")
	local list: any = playerGui:WaitForChild("Scoreboard"):WaitForChild("List")
	local function fit()
		local screen = gui.Root.AbsoluteSize
		if screen.Y < PHONE_HEIGHT then
			sign.Size, gui.Root.Position = UDim2.fromScale(PHONE_SCALE, PHONE_SCALE), UDim2.new()
			return
		end
		local edge = gui.Root.AbsolutePosition.X - gui.Root.Position.X.Offset
		local from = quests.AbsolutePosition.X + quests.AbsoluteSize.X - edge + BESIDE * screen.Y
		local to = list.AbsolutePosition.X - edge - BESIDE * screen.Y
		local full = board.Size.X.Scale * math.min(screen.X, screen.Y * sign.UIAspectRatioConstraint.AspectRatio) -- how wide the sign is by itself
		local scale = math.clamp((to - from) / full, SMALLEST, 1)
		local half = full * scale / 2
		sign.Size = UDim2.fromScale(scale, scale)
		gui.Root.Position = UDim2.fromOffset(math.max(from + half, math.min(screen.X / 2, to - half)) - screen.X / 2, 0)
	end
	for _, thing in { gui.Root, quests, list } do thing:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() task.defer(fit) end) end
	fit()

	-- The Loadout menu fills the screen, so the sign waits behind it.
	loadoutMenu = playerGui:WaitForChild("Loadout"):WaitForChild("Menu")
	local function cover() gui.Enabled = not loadoutMenu.Visible end
	loadoutMenu:GetPropertyChangedSignal("Visible"):Connect(cover)
	cover()

	round.AttributeChanged:Connect(function(name: string)
		-- Last call: the countdown started and this player hasn't voted.
		if name == "State" and round:GetAttribute("State") == "Countdown" and myVote == nil and #options() > 0 and not LobbyRewardsController.busy() then setShown(true) end
		MapVoteController.refresh()
	end)
	LobbyRewardsController.finished:Connect(function()
		if myVote == nil and #options() > 0 then setShown(true) end
		MapVoteController.refresh()
	end)
	Players.LocalPlayer:GetPropertyChangedSignal("Team"):Connect(MapVoteController.refresh)
	Players.LocalPlayer:GetAttributeChangedSignal("SittingOut"):Connect(MapVoteController.refresh)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(MapVoteController.refresh)
	RunService:BindToRenderStep("MapVote", Enum.RenderPriority.Camera.Value + 3, render)
	MapVoteController.refresh()
	while true do
		updateTimer()
		task.wait(0.1)
	end
end

return MapVoteController
