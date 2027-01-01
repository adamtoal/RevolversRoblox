--!strict
-- Medals for your own special kills, under the score: each slams in, throws a few sparks, gets a shine, then all drift up and fade.
-- The server decides who earned what (MedalService). Drives the hand-built StarterGui.Medals; the look lives there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any

local FIRST, STEP = 0.15, 0.15 -- seconds: the first one starts, then each next one
local SLAM, LAND = 0.34, 0.175 -- how long one takes to settle, and when it hits
local SPARKS, SPARK_TIME = 12, 0.42
local NAME_AT, NAME_TIME = 0.21, 0.24
local SHINE_AT, SHINE_TIME, SHINE_WIDTH, SHINE_DIM = 0.43, 0.55, 0.22, 0.85
local FADE, RISE = 0.32, 0.1 -- seconds, and row heights

local MedalController = {}

local gui: any
local rowSize: UDim2
local shown: { any } = {}
local step: RBXScriptConnection?

-- The value at time t of a line through time, value pairs.
local function curve(t: number, ...: number): number
	local p = { ... }
	if t <= p[1] then return p[2] end
	for i = 3, #p, 2 do
		if t < p[i] then return p[i - 1] + (p[i + 1] - p[i - 1]) * (t - p[i - 2]) / (p[i] - p[i - 2]) end
	end
	return p[#p]
end

local function clear()
	if step then step:Disconnect() end
	step = nil
	for _, medal in shown do medal:Destroy() end
	table.clear(shown)
end

-- A bright band that crosses the picture: everything beside it is a little darker for a moment.
local function shine(gradient: UIGradient, u: number)
	gradient.Enabled = u > 0 and u < 1
	if not gradient.Enabled then return end
	local dim = Color3.new(1, 1, 1):Lerp(Color3.new(SHINE_DIM, SHINE_DIM, SHINE_DIM), math.sin(u * math.pi))
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, dim), ColorSequenceKeypoint.new(0.5 - SHINE_WIDTH, dim), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5 + SHINE_WIDTH, dim), ColorSequenceKeypoint.new(1, dim),
	})
	gradient.Offset = Vector2.new(-0.8 + 1.6 * u, 0)
end

local function draw(medal: any, t: number, leaving: number)
	medal.Visible = t > 0
	if t <= 0 then return end
	local pic, name, ring = medal.Picture, medal.Title, medal.Ring
	pic.UIScale.Scale = curve(t, 0, 2.3, LAND, 0.9, 0.26, 1.05, SLAM, 1)
	pic.Rotation = curve(t, 0, -14, LAND, 2, SLAM, 0)
	pic.ImageTransparency = math.max(1 - t / 0.06, leaving)
	shine(pic.UIGradient, (t - SHINE_AT) / SHINE_TIME)

	local out = 1 - (1 - curve(t, LAND, 0, LAND + SPARK_TIME, 1)) ^ 2
	ring.Visible = t > LAND and out < 1
	ring.Size = UDim2.fromScale(0.6 + 0.75 * out, 0.6 + 0.75 * out)
	ring.UIStroke.Transparency = 0.25 + 0.75 * out
	for i, spark in medal.Sparks:GetChildren() do
		spark.Visible = ring.Visible
		local angle = math.rad(i * 360 / SPARKS + 8)
		local distance = 0.36 + out * (0.3 + i % 3 * 0.08)
		spark.Position = UDim2.fromScale(0.5 + math.sin(angle) * distance, 0.5 - math.cos(angle) * distance)
		spark.Rotation = math.deg(angle)
		spark.Size = UDim2.fromScale(0.04, 0.17 * (1 - out) + 0.02)
		spark.BackgroundTransparency = curve(out, 0.6, 0, 1, 1)
	end

	name.UIScale.Scale = curve(t, NAME_AT, 0.7, NAME_AT + NAME_TIME * 0.6, 1.08, NAME_AT + NAME_TIME, 1)
	local hidden = math.max(1 - curve(t, NAME_AT, 0, NAME_AT + 0.08, 1), leaving)
	for _, label in { name.Label, name.Shadow } do
		label.TextTransparency, label.UIStroke.Transparency = hidden, hidden
	end
end

local function show(ids: { string })
	clear()
	if not PlayerSettings.get("Medals") then return end
	for _, medal in Config.List do -- keeps the order of the list, and skips ids it doesn't know
		if not table.find(ids, medal.Id) then continue end
		local item = gui.Templates.Medal:Clone()
		item.Name, item.Picture.Image = medal.Id, medal.Image
		item.Title.Label.Text, item.Title.Shadow.Text = medal.Name, medal.Name
		for _ = 2, SPARKS do item.Sparks.Spark:Clone().Parent = item.Sparks end
		table.insert(shown, item)
	end
	local count, width = #shown, gui.Templates.Medal.Size.X.Scale
	for i, item in shown do
		item.Position = UDim2.fromScale(0.5 + (i - (count + 1) / 2) * width, 0.5)
		item.Visible = false
		item.Parent = gui.Row
	end

	local size = PlayerSettings.get("HudSize")
	local home, started = (gui.Templates:GetAttribute("RowY") :: number) * size, os.clock() -- bigger ones lower: clear of the score
	gui.Row.Size = UDim2.fromScale(rowSize.X.Scale, rowSize.Y.Scale * size)
	local leave = FIRST + (count - 1) * STEP + SLAM + Config.Hold
	step = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t >= leave + FADE then return clear() end
		local leaving = curve(t, leave, 0, leave + FADE, 1) ^ 2
		gui.Row.Position = UDim2.fromScale(0.5, home - RISE * leaving * gui.Row.Size.Y.Scale)
		for i, item in shown do draw(item, t - FIRST - (i - 1) * STEP, leaving) end
	end)
end

function MedalController.start()
	gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("Medals")
	rowSize = gui:WaitForChild("Row").Size
	Remotes.get("Medals").OnClientEvent:Connect(show)
	ReplicatedStorage:WaitForChild(Round.FOLDER_NAME):GetAttributeChangedSignal("State"):Connect(clear) -- not over the winner screen

	local pictures = {}
	for _, medal in Config.List do table.insert(pictures, medal.Image) end
	Downloads.later(Downloads.MATCH, pictures)
end

return MedalController
