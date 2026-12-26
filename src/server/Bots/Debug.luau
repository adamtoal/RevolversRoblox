--!strict
-- What the bots are doing, drawn in the world for developers (the "Paths" test button; off by default):
-- each bot's route (yellow; blue = climb, red = jump), its goal, a label with its state, and all places on the map (green).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Navigation = require(script.Parent:WaitForChild("Navigation") :: ModuleScript)

local EVERY = 0.25 -- seconds between drawings

local Debug = { on = false }

local folder: Folder? = nil
local drawnAt = 0

local function ball(at: Vector3, size: number, color: Color3)
	local part = Instance.new("Part")
	part.Shape, part.Size, part.Position, part.Color = Enum.PartType.Ball, Vector3.one * size, at, color
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.Neon
	part.Parent = folder
end

function Debug.toggle()
	Debug.on = not Debug.on
	if folder then folder:Destroy() end
	folder = nil
end

function Debug.step(walkers: { [any]: any }, cost: number)
	if not Debug.on or os.clock() - drawnAt < EVERY then return end
	drawnAt = os.clock()
	if folder then folder:Destroy() end
	local new = Instance.new("Folder")
	new.Name = "BotDebug"
	folder = new
	for bot, walker in walkers do
		local character = Participants.character(bot)
		local head = character and character:FindFirstChild("Head")
		if head == nil then continue end
		local board = Instance.new("BillboardGui")
		board.Adornee, board.Size, board.StudsOffset, board.AlwaysOnTop = head :: any, UDim2.fromOffset(190, 34), Vector3.new(0, 2.6, 0), true
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.TextColor3, label.TextStrokeTransparency, label.TextSize = UDim2.fromScale(1, 1), 1, Color3.new(1, 1, 1), 0, 13
		label.Text = `{Participants.displayName(bot)}: {walker.state}, stuck {walker.stuckCount}\nroutes {Navigation.routes} ({Navigation.failed} failed), {math.round(cost * 1e6)} us`
		label.Parent = board
		board.Parent = new
		for i, point in walker.route or {} do
			if i < walker.index then continue end
			local color = if point.Label == "Climb" then Color3.new(0.2, 0.5, 1) elseif point.Action == Enum.PathWaypointAction.Jump then Color3.new(1, 0.2, 0.2) else Color3.new(1, 0.85, 0.2)
			ball(point.Position + Vector3.yAxis, if i == #walker.route then 2 else 0.5, color)
		end
	end
	for _, place in Navigation.current do ball(place, 0.8, Color3.new(0.2, 1, 0.3)) end
	new.Parent = Workspace
end

return Debug
