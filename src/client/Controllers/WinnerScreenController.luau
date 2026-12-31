--!strict
-- The end of a round (UI: adamtoal): the winning team poses on the map with their revolvers, next to a board with
-- everyone's kills, deaths and best streak. Drives the hand-built StarterGui.WinnerScreen; the look lives there.
-- Without teams the best three pose and everyone is ranked on one board, in Bounty with the winner's bounty under the title.
-- Reads State, Mode, EndsAt, Winner, CowboysScore and SheriffsScore on ReplicatedStorage.Round.
-- Where they pose: the CFrame attribute WinnerSpot on the map, a point on the ground facing the camera (docs/ASSETS.md).
-- Stats: the player attributes RoundKills, RoundDeaths and RoundStreak if the server sets them. Otherwise they are
-- counted here from the Eliminated remote, which misses whatever happened before this player joined.
-- Under the board: what the round paid you (Ui/RoundRewards).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Bounty = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bounty") :: ModuleScript)
local Cash = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Cash") :: ModuleScript) :: any
local RoundRewards = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("RoundRewards") :: ModuleScript) :: any
local Metal = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Metal") :: ModuleScript) :: any
local UiSounds = require((script.Parent :: any).Parent.Ui:WaitForChild("UiSounds") :: ModuleScript) :: any
local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits") :: ModuleScript)
local Charm = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Charm") :: ModuleScript)
local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Round = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Round") :: ModuleScript)
local Standings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Standings") :: ModuleScript)
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript) :: any

local LAST_KILL_TIME = 1.2 -- seconds the last elimination stays on screen before the camera cuts away
local PHONE_HEIGHT, PHONE_SCALE = 560, 1.1
local TITLE_LEFT = 0.019 -- of the screen's width
local TITLE_GAP = 0.01 -- between the title and the board, of the screen's width
local TITLES: { [string]: any } = {
	Cowboys = { text = "Cowboys win!", color = Color3.fromRGB(255, 138, 99) },
	Sheriffs = { text = "Sheriffs win!", color = Color3.fromRGB(108, 196, 255) },
	Draw = { text = "It's a draw!", color = Color3.fromRGB(255, 231, 160) },
}
local ALONE_COLOR, PODIUM = Color3.fromHex("ffd98a"), 3
local CHARACTERS = { Cowboys = "Cowboy", Sheriffs = "Sheriff" }

-- The board, in pixels of its 520x560 design.
local WIDTH, HEIGHT = 520, 560
local EDGE, HEADER, ROW, PANEL_GAP = 16, 58, 35, 14
local REWARDS_GAP, REWARDS = 18, 122 -- the space above the rewards, and their height
local COUNTDOWN_GAP, COUNTDOWN = 16, 28
local ROOM = 0.9 -- of the screen height, for all of that; more rows than fit make it smaller

-- Seen from the camera: right, up and towards it, in studs from WinnerSpot.
local PLACES = { Vector3.new(0, 0, 0), Vector3.new(-4.9, 0, -2), Vector3.new(4.6, 0, -1.6), Vector3.new(-10.6, 0, -4.2) }
local CAMERA_FROM, CAMERA_TO = Vector3.new(3.1, 2.7, 10.8), Vector3.new(3.6, 4.1, 0)
local CAMERA_PUSH = 0.5 -- studs the camera drifts closer
local FIELD_OF_VIEW, DESIGN_ASPECT = 70, 1600 / 732 -- narrower screens get a wider view, so everyone stays in shot
local NAME_DROP, NAME_NEARNESS = 0.55, 0.68 -- studs under the feet; how far along the way from the camera
local HIP_HEIGHT = 3 -- from the ground to the HumanoidRootPart
-- Joint angles in degrees, best player first.
local POSES: { { [string]: Vector3 } } = {
	{ LeftShoulder = Vector3.new(-14, 0, -16), RightShoulder = Vector3.new(165, 0, 4), RightElbow = Vector3.new(10, 0, 0), Neck = Vector3.new(5, 0, 0) },
	{ LeftShoulder = Vector3.new(0, 0, -6), RightShoulder = Vector3.new(45, 0, 4), RightElbow = Vector3.new(100, 0, 0) },
	{ LeftShoulder = Vector3.new(168, 0, -8), LeftElbow = Vector3.new(12, 0, 0), RightShoulder = Vector3.new(8, 0, 6), RightElbow = Vector3.new(12, 0, 0), Neck = Vector3.new(5, 0, 0) },
	{ LeftShoulder = Vector3.new(-10, 0, -8), RightShoulder = Vector3.new(60, 0, 4), RightElbow = Vector3.new(85, 0, 0) },
}
local LEGS = { LeftHip = Vector3.new(0, 0, -4), RightHip = Vector3.new(0, 0, 4) }

type Stats = { kills: number, deaths: number, streak: number, run: number }

local WinnerScreenController = {}

local me = Players.LocalPlayer
local round: any, gui: any, board: any, playerGui: any, loadoutMenu: any
local counted: { [Participants.Participant]: Stats } = {}
local made: { Instance } = {} -- everything to remove when the screen closes
local joints: { { joint: any, pose: Vector3, phase: number } } = {}
local shown = false
local shownAt = 0
local stopRewards: (() -> ())? = nil
local due = 0 -- goes up whenever the round changes state, so an old delay knows to stop
local spot: CFrame? = nil

local function count(player: Participants.Participant): Stats
	local stats = counted[player]
	if stats == nil then
		stats = { kills = 0, deaths = 0, streak = 0, run = 0 }
		counted[player] = stats
	end
	return stats
end

local function read(player: Participants.Participant): Stats
	local own = count(player)
	return {
		kills = (player:GetAttribute("RoundKills") :: number?) or own.kills,
		deaths = (player:GetAttribute("RoundDeaths") :: number?) or own.deaths,
		streak = (player:GetAttribute("RoundStreak") :: number?) or own.streak,
		run = 0,
	}
end

-- A team's players and bots, most kills first, then fewest deaths.
local function ranked(team: string): { Participants.Participant }
	local list = {}
	for _, who in Participants.all() do
		if Participants.team(who) == team then table.insert(list, who) end
	end
	table.sort(list, function(a, b)
		local x, y = read(a), read(b)
		if x.kills ~= y.kills then return x.kills > y.kills end
		if x.deaths ~= y.deaths then return x.deaths < y.deaths end
		return Participants.displayName(a) < Participants.displayName(b)
	end)
	return list
end

local function tween(object: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad), goal):Play()
end

---------------------------------------------------------------- winners on the map

local function pose(player: Participants.Participant, index: number, at: CFrame)
	local assets = ReplicatedStorage.Assets :: any
	local place = PLACES[index]
	local feet = at * Vector3.new(-place.X, HIP_HEIGHT, -place.Z)
	local eye = at * Vector3.new(-CAMERA_FROM.X, HIP_HEIGHT, -CAMERA_FROM.Z)

	local character = Outfits.model(player:GetAttribute("EquippedCharacters"), (CHARACTERS :: any)[Participants.team(player)]):Clone() :: any
	character.Name = "Winner"
	for _, d in character:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = d.Name == "HumanoidRootPart", false, false, false
		elseif d:IsA("AnimationConstraint") then
			table.insert(joints, { joint = d, pose = POSES[index][d.Name] or (LEGS :: any)[d.Name] or Vector3.zero, phase = index * 1.7 })
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	character:PivotTo(CFrame.lookAt(feet, eye) * character.HumanoidRootPart.CFrame:ToObjectSpace(character:GetPivot()))

	-- The gun goes in the hand the way RevolverService does it.
	local skin = player:GetAttribute("EquippedRevolvers")
	local gun = (assets.Revolvers:FindFirstChild(if type(skin) == "string" then skin else "Base") or assets.Revolvers.Base):Clone()
	gun.Name = "Revolver"
	for _, d in gun:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = false, false, false, false end
	end
	Charm.hang(gun, player, skin or "Base")
	local hand = character.RightHand
	local motor = Instance.new("Motor6D")
	motor.Part0, motor.Part1 = hand, gun.Frame
	motor.C0, motor.C1 = hand.RightGripAttachment.CFrame, gun.Frame.Grip.CFrame
	gun:PivotTo(hand.CFrame * motor.C0 * motor.C1:Inverse() * gun.Frame.CFrame:ToObjectSpace(gun:GetPivot()))
	gun.Parent = character
	motor.Parent = hand

	local tag = gui.Templates.NameTag:Clone()
	tag.Label.Text = Participants.displayName(player)
	tag.Adornee = character.HumanoidRootPart
	-- Seen just under the boots, but close enough to the camera to stay clear of the ground.
	local camera = at * Vector3.new(-CAMERA_FROM.X, CAMERA_FROM.Y, -CAMERA_FROM.Z)
	local under = camera:Lerp(feet - Vector3.yAxis * (HIP_HEIGHT + NAME_DROP), NAME_NEARNESS)
	tag.StudsOffsetWorldSpace = character.HumanoidRootPart.CFrame:PointToObjectSpace(under) -- despite its name, it turns with the character
	character.Parent = Workspace
	tag.Parent = playerGui
	table.insert(made, character)
	table.insert(made, tag)
end

-- The poster over the head of who won a Bounty match.
local function crown(character: any)
	local poster = gui.Templates.Wanted:Clone()
	poster.Adornee = character:FindFirstChild("Head")
	poster.Parent = playerGui
	table.insert(made, poster)
end

-- Holds the poses, breathing a little so nobody looks frozen.
local function animate()
	local t = os.clock()
	for _, item in joints do
		local angles = item.pose
		local breath = math.sin(t * 2.1 + item.phase)
		if item.joint.Name:find("Shoulder") then
			angles += Vector3.new(breath * 2.5, 0, 0)
		elseif item.joint.Name == "Neck" then
			angles += Vector3.new(breath * 1.5, math.sin(t * 0.8 + item.phase) * 5, 0)
		end
		item.joint.Transform = CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
	end
end

-- The players themselves are still standing around the map: keep them out of the shot.
local function hidePlayers(hidden: boolean)
	for _, who in Participants.all() do
		local character = Participants.character(who)
		if character == nil then continue end
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = if hidden then Enum.HumanoidDisplayDistanceType.None else Enum.HumanoidDisplayDistanceType.Viewer
		end
	end
end

local function render()
	if not shown then return end
	local left = math.max(math.ceil((round:GetAttribute("EndsAt") or 0) - Workspace:GetServerTimeNow()), 0)
	board.Countdown.Text = `Back to the saloon in {left}`

	local camera = Workspace.CurrentCamera
	local at = spot
	if at == nil or camera == nil then return end
	hidePlayers(true)
	local push = CAMERA_PUSH * (1 - math.exp(-(os.clock() - shownAt) / 4))
	local size = camera.ViewportSize
	local wider = math.max(DESIGN_ASPECT * size.Y / math.max(size.X, 1), 1)
	camera.FieldOfView = math.deg(2 * math.atan(math.tan(math.rad(FIELD_OF_VIEW / 2)) * wider))
	camera.CFrame = CFrame.lookAt(
		at * Vector3.new(-CAMERA_FROM.X, CAMERA_FROM.Y, -CAMERA_FROM.Z + push),
		at * Vector3.new(-CAMERA_TO.X, CAMERA_TO.Y, -CAMERA_TO.Z)
	)
end

---------------------------------------------------------------- board

-- Puts a frame at a design-pixel rect, keeping its corner and outline the size its attributes say.
local function place(frame: any, x: number, y: number, width: number, height: number)
	frame.Position = UDim2.fromScale(x / WIDTH, y / HEIGHT)
	frame.Size = UDim2.fromScale(width / WIDTH, height / HEIGHT)
	local side = math.min(width, height)
	frame.UICorner.CornerRadius = UDim.new(frame:GetAttribute("Radius") / side, 0)
	frame.UIStroke.Thickness = frame:GetAttribute("Outline") / side
end

-- Returns how tall everything is, in board heights.
local function drawBoard(order: { string }, mine: number): number
	local y, width, rows = EDGE, WIDTH - 2 * EDGE, 0
	local function add(name: string): any
		local item = gui.Templates[name]:Clone()
		item.Visible = true
		table.insert(made, item)
		return item
	end
	for _, team in order do
		local bounties = team == "Bounty"
		local alone = team == "Alone" or bounties
		local members = if alone then Standings.list() else ranked(team)
		local panel, header = add("Panel"), add(team)
		local height = HEADER + 12 + #members * ROW
		place(panel, EDGE, y, width, height)
		place(header, EDGE, y, width, HEADER)
		if not alone then header.Score.Text = tostring(round:GetAttribute(team .. "Score") or 0) end
		panel.Parent, header.Parent = board, board
		for i, player in members do
			local stats = read(player)
			local row = add((if player == me then "Own" else "") .. (if bounties then "BountyRow" elseif alone then "PlaceRow" else "Row"))
			if alone then
				local place = Standings.place(player)
				local medal = row:FindFirstChild(`Medal{place}`)
				row.Place.Text = tostring(place)
				if medal then medal.Visible, row.Place.TextTransparency, row.Place.TextColor3 = true, 0, medal.UIStroke.Color end
			end
			row.Player.Text = Participants.displayName(player)
			row.Kills.Text, row.Deaths.Text = tostring(stats.kills), tostring(stats.deaths)
			if bounties then Cash.write(row.Money, Bounty.of(player), "Cash") else row.Streak.Text = tostring(stats.streak) end
			place(row, EDGE + 6, y + HEADER + 6 + (i - 1) * ROW + 1, width - 12, ROW - 2)
			row.Visible = false
			row.Parent = board
			rows += 1
			task.delay(1 + rows * 0.05, function()
				if mine == due then row.Visible = true end
			end)
		end
		y += height + PANEL_GAP
	end
	place(board.Back, 0, 0, WIDTH, y - PANEL_GAP + EDGE)
	y += EDGE - PANEL_GAP

	local lines = RoundRewards.lines()
	if lines then
		board.Rewards.Position = UDim2.fromScale(0, (y + REWARDS_GAP) / HEIGHT)
		stopRewards = RoundRewards.play(board.Rewards, lines)
		y += REWARDS_GAP + REWARDS
	end
	board.Countdown.Position = UDim2.fromScale(0, (y + COUNTDOWN_GAP) / HEIGHT)
	return (y + COUNTDOWN_GAP + COUNTDOWN) / HEIGHT
end

---------------------------------------------------------------- showing it

-- Everything else on screen steps aside. The Loadout menu hides some of these itself while it is open.
local function coverOthers(covered: boolean)
	for _, name in { "Scoreboard", "Crosshair", "KillEffects", "Loadout" } do
		local other = playerGui:FindFirstChild(name)
		if other then other.Enabled = not covered and (name == "Loadout" or name == "KillEffects" or not loadoutMenu.Visible) end
	end
	GuiService.TouchControlsEnabled = not covered and not loadoutMenu.Visible
end

local function hide()
	if not shown then return end
	shown = false
	gui.Enabled = false
	if stopRewards then stopRewards() end
	stopRewards = nil
	for _, item in made do item:Destroy() end
	table.clear(made)
	table.clear(joints)
	hidePlayers(false)
	coverOthers(false)
end

local function show()
	local winner = round:GetAttribute("Winner")
	local alone, bounties = Round.alone(), Round.mode() == "Bounty"
	local standings = Standings.list()
	local title = TITLES[winner]
	if alone and title == nil and winner ~= "" and standings[1] then title = { text = `{Participants.displayName(standings[1])} wins!`, color = ALONE_COLOR } end
	if shown or title == nil or loadoutMenu.Visible or me.Team == nil then return end -- no team: in the saloon, not in this match
	shown, shownAt = true, os.clock()
	local won = if alone then Standings.place(me) <= PODIUM else Participants.team(me) == winner
	UiSounds.play(if winner == "Draw" then "RoundDraw" elseif won then "RoundWin" else "RoundLoss")

	local map = Workspace:FindFirstChild("Map")
	local at = map and map:GetAttribute("WinnerSpot")
	spot = if typeof(at) == "CFrame" then at else nil
	if spot then
		local winners = if alone then table.move(standings, 1, PODIUM, 1, {}) elseif winner == "Draw" then {} else ranked(winner)
		if winner == "Draw" and not alone then
			for _, team in { "Cowboys", "Sheriffs" } do
				table.move(ranked(team), 1, 2, #winners + 1, winners)
			end
		end
		for i = 1, math.min(#winners, #PLACES) do pose(winners[i], i, spot) end
		if bounties and winner ~= "Draw" and winners[1] then crown(made[1]) end -- the first one posed
	end

	local tall = drawBoard(if bounties then { "Bounty" } elseif alone then { "Alone" } elseif winner == "Sheriffs" then { "Sheriffs", "Cowboys" } else { "Cowboys", "Sheriffs" }, due)
	coverOthers(true)
	local label = gui.Root.Title
	label.Text = title.text
	Metal.dress(label, title.color, true)
	label.UIScale.Scale = 1.5
	tween(label.UIScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)

	local scale = if gui.Root.AbsoluteSize.Y < PHONE_HEIGHT then PHONE_SCALE else 1
	local size, rest = board:GetAttribute("DesignSize") :: Vector2, board:GetAttribute("Rest") :: UDim2
	scale = math.min(scale, ROOM / (tall * size.Y))
	board.Size = UDim2.fromScale(size.X * scale, size.Y * scale)
	local root = gui.Root
	local left = math.max(TITLE_LEFT, (GuiService.TopbarInset.Min.X - root.AbsolutePosition.X) / root.AbsoluteSize.X + TITLE_GAP) -- right of Roblox's own buttons
	label.Position = UDim2.fromScale(left, label.Position.Y.Scale)
	label.Size = UDim2.fromScale(rest.X.Scale - size.X * scale - left - TITLE_GAP, label.Size.Y.Scale) -- long names stay off the board
	local money = root.Money
	money.Visible = bounties and winner ~= "Draw"
	if money.Visible then
		money.Position, money.Size = UDim2.fromScale(left, money.Position.Y.Scale), UDim2.fromScale(label.Size.X.Scale, money.Size.Y.Scale)
		Cash.write(money.Label, Bounty.of(standings[1]), "Cash")
	end
	board.Position = rest + UDim2.fromScale(0.5, 0)
	task.delay(0.6, tween, board, 0.45, { Position = rest }, Enum.EasingStyle.Back)
	gui.Enabled = true
end

local function onState()
	due += 1
	local mine, state = due, round:GetAttribute("State")
	if state == "Playing" then table.clear(counted) end
	if state ~= "Ended" then
		hide()
		return
	end
	task.delay(LAST_KILL_TIME, function()
		if mine == due then show() end
	end)
end

function WinnerScreenController.start()
	playerGui = me:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("WinnerScreen")
	board = gui:WaitForChild("Root"):WaitForChild("Board")
	board:SetAttribute("DesignSize", Vector2.new(board.Size.X.Scale, board.Size.Y.Scale))
	board:SetAttribute("Rest", board.Position)
	loadoutMenu = playerGui:WaitForChild("Loadout"):WaitForChild("Menu")
	round = ReplicatedStorage:WaitForChild("Round")

	Remotes.get("Eliminated").OnClientEvent:Connect(function(killer: any, victim: any)
		-- The winning elimination can arrive just after the state says Ended. Nobody can fire by then, so counting it is safe.
		local state = round:GetAttribute("State")
		if state ~= "Playing" and state ~= "Ended" then return end
		if killer == nil or victim == nil then return end -- one of them just left
		local lost = count(victim)
		lost.deaths += 1
		lost.run = 0
		if killer ~= victim then
			local won = count(killer)
			won.kills += 1
			won.run += 1
			won.streak = math.max(won.streak, won.run)
		end
	end)
	Participants.onRemoved(function(who) counted[who] = nil end)

	round:GetAttributeChangedSignal("State"):Connect(onState)
	-- Someone still in the Loadout menu when the round ends sees the result once they close it.
	loadoutMenu:GetPropertyChangedSignal("Visible"):Connect(function()
		if loadoutMenu.Visible then
			hide()
		elseif round:GetAttribute("State") == "Ended" then
			onState()
		end
	end)

	RunService.PreSimulation:Connect(animate)
	-- After every other controller that moves the camera.
	RunService:BindToRenderStep("WinnerScreen", Enum.RenderPriority.Camera.Value + 6, render)
end

return WinnerScreenController
