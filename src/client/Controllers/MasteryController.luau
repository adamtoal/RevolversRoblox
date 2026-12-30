--!strict
-- The Gun mastery screen (UI: adamtoal): the kills of each of your guns and the charms they earned. Drives the hand-built StarterGui.GunMastery; the look lives there.
-- Pressing an earned charm hangs it from the gun (remote HangCharm), pressing the one that hangs takes it off. The server (MasteryService) decides;
-- this shows what Shared/Mastery says. Opened from the Loadout and the Challenges page, and goes back to where it was opened.
-- Where a charm hangs on a gun's picture: the attribute CharmAt on its model (x and y of the picture, and how much of its width is one stud).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Charms = require(Shared:WaitForChild("Config"):WaitForChild("Charms") :: ModuleScript) :: any
local Mastery = require(Shared:WaitForChild("Mastery") :: ModuleScript)
local Owned = require(Shared:WaitForChild("Owned") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Metal = require(Client:WaitForChild("Ui"):WaitForChild("Metal") :: ModuleScript) :: any
local buttonFx = require(Client:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local charmView = require(Client.Ui:WaitForChild("CharmView") :: ModuleScript)
local lobbyScreen = require(Client.Ui:WaitForChild("LobbyScreen") :: ModuleScript) :: any
local LoadoutController = require(script.Parent:WaitForChild("LoadoutController") :: ModuleScript) :: any

local RAYS = 4 -- degrees per second
local HANG_TALL = 2 -- studs the picture of the hanging charm shows, the loop in the middle
local CARD_TALL = 0.95
local SWING, SWING_SPEED, SWING_REST = 26, 7, 2.2 -- the charm just hung: degrees, how fast, how soon it rests
local SWAY, SWAY_SPEED = 1.6, 1.7 -- and what is left of it
local NOT_YET = Color3.fromRGB(165, 155, 148) -- darkens a charm that isn't earned
local HAVE_NOTE, NOT_NOTE = Color3.fromHex("6b340a"), Color3.fromHex("ffe6b8")
local QUICK = TweenInfo.new(0.3, Enum.EasingStyle.Quad)

local MasteryController = { NotYet = NOT_YET, onChange = function() end } -- onChange: for the Challenges page

local player = Players.LocalPlayer
local gui: any, canvas: any
local open: () -> boolean, close: () -> ()
local cards: { [string]: any } = {}
local gun = "Base"
local back: (() -> ())? = nil -- where to go when it closes; nil = the Loadout
local drawn = "" -- gun and charm on the big picture
local hungAt = -math.huge
local lastFrame = os.clock()

local function models(): any
	return (ReplicatedStorage :: any).Assets.Revolvers
end

local function count(kills: number): string
	return if kills == 1 then "1 kill" else `{kills} kills`
end

-- How full the bar is: each charm takes the same length of it.
local function filled(kills: number): number
	local before = 0
	for i, charm in Charms.List do
		if kills < charm.Kills then return (i - 1 + (kills - before) / (charm.Kills - before)) / #Charms.List end
		before = charm.Kills
	end
	return 1
end

-- A gun with the charm that hangs from it. picture: an ImageLabel with the ViewportFrames Charm and Bracket.
function MasteryController.drawPicture(picture: any, name: string)
	local kills, hung = Mastery.get(player, name)
	local model = models()[name]
	local at = model:GetAttribute("CharmAt") or Vector3.new(0.52, 0.53, 0.337)
	picture.Image = model:GetAttribute("Icon") or ""
	for _, part in { "Charm", "Bracket" } do
		local view = picture[part]
		view.Position = UDim2.fromScale(at.X, at.Y)
		view.Size = UDim2.fromScale(at.Z * HANG_TALL, at.Z * HANG_TALL * picture.AbsoluteSize.X / math.max(picture.AbsoluteSize.Y, 1))
		charmView(view, if hung == nil then nil elseif part == "Bracket" then part else hung, HANG_TALL, true, kills)
	end
end

-- Hangs an earned charm, or takes it off if it hangs already.
function MasteryController.hang(name: string, charm: string)
	local kills, hung = Mastery.get(player, name)
	if Mastery.earned(kills, charm) then Remotes.get("HangCharm"):FireServer(name, if hung == charm then "" else charm) end
end

local function drawGun()
	local kills, hung = Mastery.get(player, gun)
	local model, show = models()[gun], canvas.Show
	show.GunName.Text, show.Kills.Text = model:GetAttribute("DisplayName") or gun, count(kills)
	Metal.dress(show.GunName, model:GetAttribute("Rarity") or "Common", true)
	local key = `{gun} {hung} {kills}`
	if key ~= drawn then
		if hung and not drawn:find(`{gun} {hung} `, 1, true) then hungAt = os.clock() end
		drawn = key
		MasteryController.drawPicture(show.Picture, gun)
	end
	for _, charm in Charms.List do
		local card, have, on = cards[charm.Id], kills >= charm.Kills, hung == charm.Id
		card.Have.Enabled, card.NotYet.Enabled = have, not have
		card.Check.Visible, card.Ring.Visible = have, on
		card.Charm.ImageColor3 = if have then Color3.new(1, 1, 1) else NOT_YET
		card.Note.Text = if on then "Equipped" elseif have then "Hang it" else count(charm.Kills)
		card.Note.TextColor3 = if have then HAVE_NOTE else NOT_NOTE
		card.Note.UIStroke.Enabled = not have
		local number = card.Charm:FindFirstChild("Kills")
		if number then number.Text = tostring(math.max(kills, charm.Kills)) end
	end
	local fill = canvas.Charms.Bar.Fill
	fill.Visible = kills > 0
	TweenService:Create(fill, QUICK, { Size = UDim2.fromScale(math.max(filled(kills), 0.012), 1) }):Play()
end

-- Every gun you have, the one you carry first, then by kills.
local function drawList()
	local list = canvas.Guns.List
	local mine: { any } = {}
	local worn = player:GetAttribute("EquippedRevolvers")
	for _, model in models():GetChildren() do
		local kills, hung = Mastery.get(player, model.Name)
		if Owned.get(player, "Revolvers", model.Name) == true or kills > 0 then
			table.insert(mine, { name = model.Name, model = model, kills = kills, hung = hung, order = if model.Name == worn then -1 else model:GetAttribute("Order") or 100 })
		end
	end
	table.sort(mine, function(a, b)
		if (a.order == -1) ~= (b.order == -1) then return a.order == -1 end
		return if a.kills ~= b.kills then a.kills > b.kills else a.order < b.order
	end)
	for _, old in list:GetChildren() do old:Destroy() end
	local template = gui.Templates.Row
	local tall, step = template:GetAttribute("Height") :: number, template:GetAttribute("Step") :: number
	local total = math.max(#mine * step - (step - tall) + 0.02, 1) -- in heights of the list
	list.CanvasSize = UDim2.fromScale(0, total * list.Size.Y.Scale) -- measured against the list's parent
	for i, entry in mine do
		local row = template:Clone()
		row.Name, row.Visible, row.LayoutOrder = entry.name, true, i
		row.Position, row.Size = UDim2.fromScale(0.01, (0.01 + (i - 1) * step) / total), UDim2.fromScale(0.955, tall / total)
		row.Icon.Image = entry.model:GetAttribute("Icon") or ""
		row.GunName.Text, row.Kills.Text = entry.model:GetAttribute("DisplayName") or entry.name, count(entry.kills)
		row.Ring.Visible = entry.name == gun
		row.Parent = list
		charmView(row.Charm, entry.hung, CARD_TALL, false, entry.kills)
		row.Activated:Connect(function()
			gun = entry.name
			for _, other in list:GetChildren() do other.Ring.Visible = other == row end
			drawGun()
		end)
	end
end

local function draw()
	if not gui.Enabled then return end
	drawList()
	drawGun()
end

-- newGun: the one to show first. goBack: runs when the back button is pressed, instead of opening the Loadout.
function MasteryController.open(newGun: string, goBack: (() -> ())?)
	if not open() then return end
	gun, drawn, back = newGun, "", goBack
	canvas.Guns.List.CanvasPosition = Vector2.zero
	draw()
	hungAt = os.clock()
end

local function build()
	local card, mark = gui.Templates.Card, gui.Templates.Mark
	for i, charm in Charms.List do
		local new = card:Clone()
		new.Name, new.Visible, new.LayoutOrder, new.ZIndex = charm.Id, true, i, 10 - i -- each check lies over the next card
		new.Position += UDim2.fromScale((i - 1) * card:GetAttribute("Step"), 0)
		new.CharmName.Text = charm.Name
		new.Parent = canvas.Charms
		charmView(new.Charm, charm.Id, CARD_TALL, false, charm.Kills)
		new.Activated:Connect(function() MasteryController.hang(gun, charm.Id) end)
		cards[charm.Id] = new
		local number, bar = mark:Clone(), canvas.Charms.Bar
		number.Visible, number.Text = true, tostring(charm.Kills)
		number.Position = UDim2.fromScale(bar.Position.X.Scale + bar.Size.X.Scale * i / #Charms.List - number.Size.X.Scale - 0.007, number.Position.Y.Scale)
		number.Parent = canvas.Charms
	end
end

-- Redraws once after a burst of changes: a reset of the kills changes every gun.
local waiting = false
local function changed()
	if waiting then return end
	waiting = true
	task.defer(function()
		waiting = false
		draw()
		MasteryController.onChange()
	end)
end

local function watch(folder: Instance)
	local function follow(value: Instance)
		(value :: IntValue).Changed:Connect(changed)
		value:GetAttributeChangedSignal("Charm"):Connect(changed)
	end
	for _, value in folder:GetChildren() do follow(value) end
	folder.ChildAdded:Connect(function(value) follow(value) changed() end)
	folder.ChildRemoved:Connect(changed)
end

local function everyFrame()
	local now = os.clock()
	local dt = now - lastFrame
	lastFrame = now
	if GuiService.ReducedMotionEnabled then return end
	canvas.Show.Well.Rays.Rotation = (canvas.Show.Well.Rays.Rotation + RAYS * math.min(dt, 0.1)) % 360
	local since = now - hungAt
	canvas.Show.Picture.Charm.Rotation = SWING * math.exp(-SWING_REST * since) * math.sin(SWING_SPEED * since) + SWAY * math.sin(SWAY_SPEED * now)
end

function MasteryController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("GunMastery")
	canvas = gui:WaitForChild("Canvas")
	gui:WaitForChild("Templates"):WaitForChild("Row")
	build()
	open, close = lobbyScreen(gui, cards[Charms.List[1].Id], everyFrame)
	buttonFx(canvas.Bar.Close, function()
		close()
		if back then back() else LoadoutController.openMenu("Revolvers", gun) end
	end)
	LoadoutController.openMastery = function(shown: string) MasteryController.open(shown) end
	local folder = player:FindFirstChild("Mastery")
	if folder then watch(folder) end
	player.ChildAdded:Connect(function(child) if child.Name == "Mastery" then watch(child) end end)
end

return MasteryController
