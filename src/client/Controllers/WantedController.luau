--!strict
-- The Bounty mode in a match (UI: adamtoal): the three highest bounties and your own under them, top right, and the bills
-- that fly to your bounty at the top when you take someone down. Drives StarterGui.Scoreboard.Wanted; the look lives there.
-- The numbers at the top: ScoreboardController. Over the leader's head: NameplateController. What a kill paid: Ui/KillReward.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bounty = require(Shared:WaitForChild("Bounty") :: ModuleScript)
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Bounty") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Standings = require(Shared:WaitForChild("Standings") :: ModuleScript)
local Cash = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Cash") :: ModuleScript) :: any
local MatchBoardController = require(script.Parent:WaitForChild("MatchBoardController") :: ModuleScript) :: any

local TOP = 3
local BILLS, MORE_BILLS = 4, 8 -- for a kill, and for one that paid the streak's extra
local FLY, NEXT, CURVE = 0.76, 0.055, 0.11 -- seconds one is in the air, between two, and how far they spread in screen heights
local BILL = 0.05 -- screen heights

local WantedController = {}

local player = Players.LocalPlayer
local gui: any, board: any
type Slot = { plain: any, own: any }
local slots: { Slot } = {}

-- Another height, as a part of the whole; the corner stays as round (attributes in pixels of the design).
local function resize(frame: any, height: number)
	frame.Size = UDim2.fromScale(frame.Size.X.Scale, height)
	frame.UICorner.CornerRadius = UDim.new(frame:GetAttribute("Radius") / math.min(frame:GetAttribute("Width"), height * board:GetAttribute("Height")), 0)
end

local function fill(slot: Slot, who: Participants.Participant?, place: number, leads: boolean)
	slot.plain.Visible, slot.own.Visible = who ~= nil and who ~= player, who == player
	if who == nil then return end
	local row = if who == player then slot.own else slot.plain
	row.Place.Text, row.Place.Visible, row.Poster.Visible = tostring(place), not leads, leads
	row.Label.Text = Participants.displayName(who)
	Cash.write(row.Money, Bounty.of(who), "Cash")
end

local function draw()
	local show = Round.mode() == "Bounty" and MatchBoardController.inMatch()
	board.Visible = show
	if not show then return end
	local list, leader = Standings.list(), Standings.leader()
	local mine = table.find(list, player)
	for i = 1, TOP do fill(slots[i], list[i], if list[i] then Standings.place(list[i]) else i, list[i] ~= nil and list[i] == leader) end
	local below = mine ~= nil and mine > TOP
	fill(slots[TOP + 1], if below then player else nil, if below then Standings.place(player) else 0, false)
	board.Line.Visible = below
	for _, frame in { board.Back, board.Brass, board.Panel } do resize(frame, frame:GetAttribute(if below then "Full" else "Short")) end
end

-- Bills from where they stood to your bounty at the top.
local function fly(from: Vector2, count: number)
	local root, goal = gui.Root, gui.Score.YouBounty
	local corner, height = root.AbsolutePosition, root.AbsoluteSize.Y
	local to = goal.AbsolutePosition + goal.AbsoluteSize / 2 - corner
	for i = 1, count do
		local side = if count > 1 then (i - 1) / (count - 1) * 2 - 1 else 0 -- -1 to 1
		task.delay((i - 1) * NEXT, function()
			local bill = gui.Templates.Bill:Clone()
			local over = Vector2.new(from.X + side * CURVE * height, from.Y - CURVE * height * (1.2 - math.abs(side) * 0.4))
			bill.Visible, bill.Parent = true, gui
			local started = os.clock()
			while bill.Parent do
				local x = (os.clock() - started) / FLY
				if x >= 1 then break end
				local t = x * x * (1.8 - 0.8 * x) -- hangs a little, then goes
				local at = from * (1 - t) ^ 2 + over * 2 * t * (1 - t) + to * t * t
				local size = BILL * height * (0.55 + 0.45 * math.sin(math.pi * math.min(1, x * 1.15)))
				bill.Position, bill.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(size, size)
				bill.Rotation = side * 60 * (1 - t) * math.sin(x * 5)
				bill.ImageTransparency = math.max(1 - x / 0.06, (x - 0.92) / 0.08, 0)
				task.wait()
			end
			bill:Destroy()
		end)
	end
end

local function onKill(victim: Participants.Participant)
	if Round.mode() ~= "Bounty" or Round.state() ~= "Playing" or not gui.Enabled or GuiService.ReducedMotionEnabled then return end
	local camera, body = Workspace.CurrentCamera, Participants.character(victim)
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if camera == nil or root == nil then return end
	local at, onScreen = camera:WorldToScreenPoint(root.Position)
	if not onScreen then return end
	local streak = ((player:GetAttribute("Streak") or 0) :: number)
	fly(Vector2.new(at.X, at.Y) - gui.Root.AbsolutePosition, if table.find(Config.Streaks, streak) then MORE_BILLS else BILLS)
end

function WantedController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("Scoreboard")
	board = gui:WaitForChild("Wanted")
	for i = 1, TOP + 1 do
		local plain, own = gui.Templates.WantedRow:Clone(), gui.Templates.WantedOwnRow:Clone()
		for _, row in { plain, own } :: { any } do
			row.Name, row.Position = "Slot" .. i, UDim2.fromScale(row.Position.X.Scale, board:GetAttribute("Row" .. i))
			row.Parent = board
		end
		slots[i] = { plain = plain, own = own }
	end
	Remotes.get("Eliminated").OnClientEvent:Connect(function(killer: any, victim: any)
		if killer == player and victim then onKill(victim) end
	end)
	while true do
		draw()
		task.wait(0.1)
	end
end

return WantedController
