--!strict
-- The window in the Settings menu: a picture of a match that shows what you change. Drives StarterGui.Settings...Board.Window; the look lives there.
-- The scene is a picture taken with a field of view of 90, one for each shoulder; the outlines are white layers over it that take any colour.
-- The crosshair is the real one (CrosshairShape) and the HUD is made of copies of the real screens.
-- Everything is worked out on the screen the pictures were taken on (SCREEN), of which each tab shows a part.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Medals = require(Shared:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Settings = require(Shared:WaitForChild("Config"):WaitForChild("Settings") :: ModuleScript) :: any
local CrosshairShape = require(script.Parent:WaitForChild("CrosshairShape") :: ModuleScript) :: any
local PlayerSettings = require(script.Parent:WaitForChild("PlayerSettings") :: ModuleScript) :: any
local Portrait = require(script.Parent:WaitForChild("Portrait") :: ModuleScript) :: any

local SCREEN = Vector2.new(1920, 879)
local SPOTS = { -- where things are in the two pictures: over the heads, and what you aim at
	Right = { Enemy = Vector2.new(1041, 468), Mate = Vector2.new(1303, 474), Aim = Vector2.new(1041, 425) },
	Left = { Enemy = Vector2.new(863, 466), Mate = Vector2.new(1385, 474), Aim = Vector2.new(863, 420) },
}
local WIDE = 16 / 9 -- the part of the screen the HUD tab shows
local AIM_HEIGHT, AIM_LOWER = 480, 70 -- the Crosshair tab: how much you see, and how far its middle is under the crosshair
local PLAYERS_HEIGHT, PLAYERS_Y = 720, 500
local NAME_SIZE, NAME_ROOM = 0.034, 0.12 -- of the window: how high the names are, and how close to its sides one still fits
local FEED_TOP, FEED_LINES = 0.11, 4
local EXAMPLE_MEDAL = 3
local PLAIN = { Color3.fromRGB(122, 204, 255), Color3.fromRGB(255, 143, 118) } -- the two teams in the kill feed

local SettingsWindow = {}

local window: any
local tab = "Controls"
local hud: { [string]: any } = {}
local drawAim: (number) -> ()
local aimScale: UIScale

local function draw()
	local view = window.View
	local middle = SCREEN / 2
	local zoom = 1 / math.tan(math.rad(PlayerSettings.get("FieldOfView") / 2))
	local side = if PlayerSettings.get("CameraSide") == 1 and tab ~= "Players" then "Left" else "Right" -- there everyone stands close together
	local spots = SPOTS[side]
	local function seen(spot: Vector2): Vector2 return middle + (spot - middle) * zoom end

	local aspect = if tab == "Screen" then WIDE else view.AbsoluteSize.X / math.max(view.AbsoluteSize.Y, 1)
	local centre, height = middle, SCREEN.Y
	if tab == "Crosshair" then
		centre, height = seen(spots.Aim) + Vector2.new(0, AIM_LOWER), AIM_HEIGHT
	elseif tab == "Players" then
		centre, height = Vector2.new((seen(spots.Enemy).X + seen(spots.Mate).X) / 2, PLAYERS_Y), PLAYERS_HEIGHT
	end
	local size = Vector2.new(height * aspect, height)
	local corner = (centre - size / 2):Max(Vector2.zero):Min(SCREEN - size)

	local pixels = (view:GetAttribute("PictureWidth") :: number) / SCREEN.X
	for _, name in { "Scene", "Enemy", "Mate" } do
		local picture = view[name]
		picture.Image = picture:GetAttribute(side)
		picture.ImageRectOffset, picture.ImageRectSize = (middle + (corner - middle) / zoom) * pixels, size / zoom * pixels
	end
	local enemy, mate = Settings.EnemyColors[PlayerSettings.get("EnemyColor")], Settings.TeamColors[PlayerSettings.get("TeamColor")]
	view.Enemy.ImageColor3, view.Mate.ImageColor3 = Color3.fromHex(enemy.Line), Color3.fromHex(mate.Line)

	local scale = view.AbsoluteSize.Y / height
	local function place(item: GuiObject, spot: Vector2)
		local at = (seen(spot) - corner) / size
		item.Position = UDim2.fromScale(at.X, at.Y)
	end
	for label, color in { [view.EnemyName] = enemy, [view.MateName] = mate } :: { [any]: any } do
		place(label, if label == view.EnemyName then spots.Enemy else spots.Mate)
		label.TextColor3, label.TextSize = Color3.fromHex(color.Name), view.AbsoluteSize.Y * NAME_SIZE
		label.Visible = PlayerSettings.get("Names") and math.abs(label.Position.X.Scale - 0.5) < 0.5 - NAME_ROOM
	end
	place(view.Aim, spots.Aim)
	aimScale.Scale = scale
	drawAim(0)

	view.Hud.Visible = tab == "Screen"
	if not view.Hud.Visible or hud.Score == nil then return end
	local big, screen = PlayerSettings.get("HudSize"), view.Hud.AbsoluteSize.Y
	for name, item in hud do
		local plain = item:GetAttribute("Plain") :: UDim2
		item.Size = if name == "Controls" then plain else UDim2.fromScale(plain.X.Scale * (if name == "Score" then big else 1), plain.Y.Scale * big)
	end
	hud.Controls.UIScale.Scale = screen / SCREEN.Y * big
	hud.Controls.Visible = PlayerSettings.get("ControlsList") and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch
	hud.Feed.Visible, hud.Medal.Visible, hud.Poster.Visible = PlayerSettings.get("KillFeed"), PlayerSettings.get("Medals"), PlayerSettings.get("StreakPosters")
	hud.Medal.Position = UDim2.fromScale(0.5, StarterGui.Medals.Templates:GetAttribute("RowY") * big)
	for _, line in hud.Feed:GetChildren() do
		local text = hud.Feed.AbsoluteSize.Y / FEED_LINES * 0.64
		line.Killer.TextSize, line.Victim.TextSize = text, text
	end
end

-- Copies of the real screens, with something on them.
local function makeHud()
	local parent, own = window.View.Hud, Players.LocalPlayer.DisplayName
	parent:ClearAllChildren()
	local starter, screens = StarterGui :: any, Players.LocalPlayer.PlayerGui :: any
	local function add(name: string, item: any): any
		item:SetAttribute("Plain", item.Size)
		item.Visible, item.Parent, hud[name] = true, parent, item
		return item
	end

	local score = add("Score", starter.Scoreboard.Score:Clone())
	score.Clock.Time.Text, score.Clock.Goal.Text, score.Cowboys.Label.Text, score.Sheriffs.Label.Text = "2:41", "First to 45", "12", "15"

	local feed = Instance.new("Frame")
	feed.BackgroundTransparency, feed.AnchorPoint = 1, starter.KillFeed.Feed.AnchorPoint
	feed.Position, feed.Size = UDim2.fromScale(starter.KillFeed.Feed.Position.X.Scale, FEED_TOP), starter.KillFeed.Feed.Size
	for i, names in { { own, "quick_hank" }, { "rusty_boot", "dusty_dan" } } do
		local line = starter.KillFeed.Line:Clone()
		line.Position, line.Visible = UDim2.fromScale(0, (i - 1) / FEED_LINES), true
		line.Gun.ImageTransparency = 0
		for k, label in { line.Killer, line.Victim } do
			label.Text, label.TextTransparency, label.TextColor3 = names[k], 0, if names[k] == own then Color3.new(1, 1, 1) else PLAIN[if i == k then 1 else 2]
		end
		line.Parent = feed
	end
	add("Feed", feed)

	local row = starter.Medals.Row:Clone()
	local medal = starter.Medals.Templates.Medal:Clone()
	medal.Picture.Image, medal.Visible, medal.Parent = Medals.List[EXAMPLE_MEDAL].Image, true, row
	medal.Title.Label.Text, medal.Title.Shadow.Text = Medals.List[EXAMPLE_MEDAL].Name, Medals.List[EXAMPLE_MEDAL].Name
	medal.Sparks.Visible = false
	add("Medal", row)

	local poster = add("Poster", starter.StreakPoster.Poster:Clone())
	poster.PlayerName.Text = own
	task.spawn(Portrait, poster.Photo, Players.LocalPlayer, true)

	add("Controls", screens.Controls.List:Clone()) -- this one already has the right keys or buttons
end

function SettingsWindow.tab(name: string)
	tab = name
	local shape = if name == "Screen" then "Wide" else "Tall"
	window.View.Size, window.Edge.Size = window.View:GetAttribute(shape), window.Edge:GetAttribute(shape)
	draw()
end

-- The menu opens or closes.
function SettingsWindow.open(open: boolean)
	table.clear(hud)
	if open then
		makeHud()
		draw()
	else
		window.View.Hud:ClearAllChildren()
	end
end

function SettingsWindow.start(frame: any)
	window = frame
	drawAim = CrosshairShape(window.View.Aim)
	aimScale = Instance.new("UIScale")
	aimScale.Parent = window.View.Aim
	for name in Settings.Defaults do PlayerSettings.follow(name, function() draw() end) end
	window.View:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
end

return SettingsWindow
