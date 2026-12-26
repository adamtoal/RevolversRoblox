--!strict
-- What the bots are doing, drawn for the owner alone ("Show paths" in the admin menu; it lives in their PlayerGui, so nobody
-- else gets it):
-- each bot's route (yellow; blue = climb, red = jump), its goal, a label with its state, a line of sight to its target, and all places on the map (green).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Difficulty = require(script.Parent:WaitForChild("Difficulty") :: ModuleScript)
local Navigation = require(script.Parent:WaitForChild("Navigation") :: ModuleScript)

local EVERY = 0.25 -- seconds between drawings

local Debug = { viewer = nil :: Player? }

local folder: Folder? = nil
local drawnAt = 0

local function ball(at: Vector3, size: number, color: Color3)
	local dot = Instance.new("SphereHandleAdornment")
	dot.Radius, dot.CFrame, dot.Color3, dot.Adornee = size / 2, CFrame.new(at), color, Workspace.Terrain
	dot.AlwaysOnTop, dot.ZIndex, dot.Transparency = true, 1, 0.2
	dot.Parent = folder
end

function Debug.show(viewer: Player?)
	Debug.viewer = viewer
	if folder then folder:Destroy() end
	folder = nil
end

function Debug.step(brains: { [any]: any }, cost: number)
	local viewer = Debug.viewer
	if viewer == nil or os.clock() - drawnAt < EVERY then return end
	drawnAt = os.clock()
	if folder then folder:Destroy() end
	local new = Instance.new("Folder")
	new.Name = "BotDebug"
	folder = new
	for bot, brain in brains do
		local walker = brain.walker
		local character = Participants.character(bot)
		local head = character and character:FindFirstChild("Head")
		if head == nil then continue end
		local board = Instance.new("BillboardGui")
		board.Adornee, board.Size, board.StudsOffset, board.AlwaysOnTop = head :: any, UDim2.fromOffset(230, 50), Vector3.new(0, 2.6, 0), true
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.TextColor3, label.TextStrokeTransparency, label.TextSize = UDim2.fromScale(1, 1), 1, Color3.new(1, 1, 1), 0, 13
		local target = brain.target and Participants.displayName(brain.target)
		label.Text = `{Participants.displayName(bot)} {brain.styleName}: {walker.state}{if target then " " .. target else ""}, stuck {walker.stuckCount}\nreacts {math.round(brain.skill.Reaction * 1000)} ms, aims {math.round(brain.skill.AimError * 10) / 10} deg, difficulty {Difficulty.value}\nroutes {Navigation.routes} ({Navigation.failed} failed), {math.round(cost * 1e6)} us`
		label.Parent = board
		board.Parent = new
		if target then ball(brain.belief, 0.8, Color3.new(1, 0.3, 1)) end
		for i, point in walker.route or {} do
			if i < walker.index then continue end
			local color = if point.Label == "Climb" then Color3.new(0.2, 0.5, 1) elseif point.Action == Enum.PathWaypointAction.Jump then Color3.new(1, 0.2, 0.2) else Color3.new(1, 0.85, 0.2)
			ball(point.Position + Vector3.yAxis, if i == #walker.route then 2 else 0.5, color)
		end
	end
	for _, place in Navigation.current do ball(place, 0.8, Color3.new(0.2, 1, 0.3)) end
	new.Parent = viewer:FindFirstChild("PlayerGui")
end

return Debug
