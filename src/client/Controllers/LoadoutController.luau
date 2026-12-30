--!strict
-- The Loadout menu (UI: adamtoal). Drives the hand-built StarterGui.Loadout; the look lives there.
-- Items are found by themselves: everything in Assets.Revolvers, Assets.Outfits and Effects.DeathEffects
-- becomes a card in the grid (what is worn first, then owned, then the rest, the rarest first), described by its attributes DisplayName, Rarity, Description, Order and Icon.
-- Keep Description to 50 characters: longer text attributes never reach the client under Server Authority.
-- The preview is the real model on a small client-only stage far above the map. Dragging moves the camera
-- around it, so moving parts, shots and deaths play exactly as they do in a match.
-- Equip asks the server with the Equip remote (tab, item name); what is worn is read back from the player's attributes
-- EquippedRevolvers, EquippedEliminations and EquippedCharacters. Until the server has that remote, Equip only changes this menu.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Cases = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Cases") :: ModuleScript) :: any
local CaseOdds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CaseOdds") :: ModuleScript)
local Combat = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript) :: any
local Products = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Products") :: ModuleScript) :: any
local Charm = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Charm") :: ModuleScript)
local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits") :: ModuleScript)
local inLobby = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("InLobby") :: ModuleScript) :: any
local Owned = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Owned") :: ModuleScript)
local RobuxPrice = require((script.Parent :: any).Parent.Ui:WaitForChild("RobuxPrice") :: ModuleScript) :: any
local source = require((script.Parent :: any).Parent.Ui:WaitForChild("Source") :: ModuleScript)
local Remotes = require(ReplicatedStorage.Shared:WaitForChild("Remotes") :: ModuleScript) :: any
local buttonFx = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local Juice = require(script.Parent.Parent.Ui:WaitForChild("Juice") :: ModuleScript) :: any

local OPEN_KEY = Enum.KeyCode.L
local STAGE = Vector3.new(0, 3000, 0) -- middle of the previewed item
local FIELD_OF_VIEW = 40
local BACKDROP_DISTANCE = 60
local FLOOR_DROP = 3.1 -- floor below STAGE for characters
local DRAG_SPEED = 0.006 -- radians per pixel on a 900 pixel tall screen
local STICK_SPEED = 3 -- radians per second
local FIRST_SHOT_DELAY = 0.45
local GUN_CENTRE = Vector3.new(0, 0.22, -0.85) -- middle of a revolver, from its Frame; a gun of another shape has its own (attribute Centre, and Fit: how much more room it needs)

local RARITY: { [string]: { Color3 } } = { -- light, middle, dark
	Common = { Color3.fromHex("b9c6d2"), Color3.fromHex("7f90a1"), Color3.fromHex("4d5b69") },
	Rare = { Color3.fromHex("5cc8ff"), Color3.fromHex("1b86ea"), Color3.fromHex("0b4a9c") },
	Epic = { Color3.fromHex("c98bff"), Color3.fromHex("8a3be0"), Color3.fromHex("4a1690") },
	Legendary = { Color3.fromHex("ffd257"), Color3.fromHex("f59a0c"), Color3.fromHex("a34d00") },
	Mythic = { Color3.fromHex("ff7d5e"), Color3.fromHex("dd2a2a"), Color3.fromHex("7d0d18") },
	Secret = { Color3.fromHex("ffffff"), Color3.fromHex("ffd9d9"), Color3.fromHex("c4131a") },
}
local Metal = require(script.Parent.Parent.Ui:WaitForChild("Metal") :: ModuleScript) :: any
local StarsMoment = require(script.Parent.Parent.Ui:WaitForChild("StarsMoment") :: ModuleScript) :: any
local UiMotion = require(ReplicatedStorage.Shared.Config:WaitForChild("UiMotion") :: ModuleScript) :: any

local CARD_WAYS = { "Slide", "Pop", "Flip" } -- how the cards change with the tab or the filter
local LOCKED = Color3.fromHex("858585") -- what isn't owned is this much darker
local RANK = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 5, Secret = 6 } -- Secret: only on gifts (OnlyFor), so nobody else ever sees that it exists

-- fit: studs that must stay visible (width, height). view: starting yaw and pitch. pitch: how far it can tilt.
local TABS: { [string]: any } = {
	Revolvers = { fit = Vector2.new(2.75, 1.9), view = Vector2.new(-0.28, -0.14), pitch = NumberRange.new(-1.2, 1.2) },
	Characters = { fit = Vector2.new(5, 6.6), view = Vector2.new(0.45, -0.1), pitch = NumberRange.new(-0.7, -0.06), floor = 7 },
	Eliminations = { fit = Vector2.new(11, 8), view = Vector2.new(0.1, -0.2), pitch = NumberRange.new(-0.7, -0.12), floor = 26 },
}

local LoadoutController = {}
LoadoutController.openMastery = function(_gun: string) end -- the charms of a gun; set by MasteryController
LoadoutController.picture = nil :: any -- further down
LoadoutController.getLocked = function(_tab: string, _itemName: string, _rarity: string) end -- goes to where a locked item can be had; set by HudController

local player = Players.LocalPlayer
local assets: any, effects: any, gui: any, menu: any, canvas: any
local stage: Folder? = nil
local backdrop: BasePart, floor: any, backdropGui: SurfaceGui

local base = CFrame.identity -- which way the stage faces: the starting camera has the sun behind it

local isOpen = false
local tab = "Revolvers"
local selected: Instance? = nil
local pack: string? = nil -- the shop's pack that is being looked at (openPack): then the row holds only what is in it
local sureUntil = 0 -- pressing Sell again before this sells
local equipped: { [string]: string } = { Revolvers = "Base", Eliminations = "Dramatic", Characters = "Default" }
local cards: { [Instance]: any } = {}
local shown: { Instance } = {} -- the tab's items in the order of their cards
local filter = "All" -- or a rarity
local firePlace: UDim2 -- next to Equip; next to the wider Get it is at its attribute Beside

local model: Model? = nil
local dying: Model? = nil -- the death being played in the preview
local showing = 0 -- goes up whenever the preview changes, so waiting threads know to stop
local yaw, pitch, yawSpeed = 0, 0, 0
local dragging: InputObject? = nil
local stick = Vector2.zero
local touchedAt = 0
local firedAt = -math.huge
local shots = 0
local holsterAt = -math.huge -- when what is previewed flew off to its category button

local function tween(object: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad), goal):Play()
end

local function gradient(rarity: string): ColorSequence
	local c = RARITY[rarity] or RARITY.Common
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, c[1]), ColorSequenceKeypoint.new(0.62, c[2]), ColorSequenceKeypoint.new(1, c[3]) })
end

local function info(item: Instance, name: string, default: string): string
	local value = item:GetAttribute(name)
	return if type(value) == "string" then value else default
end

---------------------------------------------------------------- preview

local function clearPreview()
	showing += 1
	if stage then stage:ClearAllChildren() end
	if dying then dying:Destroy() end
	dying = nil
	model = nil
end

local function newCharacter(template: Model, moving: boolean): Model
	local character = template:Clone()
	character:SetAttribute("Template", template.Name)
	local idle = Instance.new("Animation")
	idle.AnimationId = (template :: any).Animate.idle:FindFirstChildOfClass("Animation").AnimationId
	for _, d in character:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = not moving or d.Name == "HumanoidRootPart", false, false, false
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.EvaluateStateMachine = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	-- Feet on the floor, facing the starting camera.
	local _, size = character:GetBoundingBox()
	character:PivotTo(CFrame.new(STAGE) * base * CFrame.Angles(0, math.pi, 0))
	local boxed = character:GetBoundingBox()
	character:PivotTo(character:GetPivot() + Vector3.yAxis * (STAGE.Y - FLOOR_DROP + size.Y / 2 - boxed.Position.Y))
	character.Parent = stage
	local animator = character:FindFirstChildWhichIsA("Animator", true)
	if moving and animator then animator:LoadAnimation(idle):Play() end
	return character
end

local function gunFrame(): CFrame
	-- Recoil: a quick kick up around the grip that settles again.
	local t = os.clock() - firedAt
	local kick = if t < 0.05 then t / 0.05 elseif t < 0.4 then (1 - (t - 0.05) / 0.35) ^ 2 else 0
	local centre = (model and model:GetAttribute("Centre") or GUN_CENTRE) :: Vector3
	return CFrame.new(STAGE) * base * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(-centre) * CFrame.new(0, 0, 0.12 * kick) * CFrame.Angles(math.rad(13) * kick, 0, 0)
end

local function fire()
	local gun = model
	if tab ~= "Revolvers" or gun == nil or os.clock() - firedAt < Combat.FireCooldown then return end
	local frame = gun:FindFirstChild("Frame") :: any
	firedAt = os.clock()
	shots += 1
	-- Straight out of the barrel and off the screen; it hits nothing.
	require(effects.ShotEffects :: ModuleScript).play(frame.Muzzle, frame.Muzzle.WorldPosition + frame.CFrame.LookVector * 40, nil, nil)
	local hammer, cylinder = frame:FindFirstChild("Hammer") :: Motor6D?, (gun :: any).Crane:FindFirstChild("Cylinder") :: Motor6D?
	if hammer then
		local rest = hammer:GetAttribute("Rest") or hammer.C0
		hammer:SetAttribute("Rest", rest)
		hammer.C0 = rest * CFrame.Angles(math.rad(-25), 0, 0)
		tween(hammer, Combat.FireCooldown * 0.6, { C0 = rest })
	end
	if cylinder then
		local rest = cylinder:GetAttribute("Rest") or cylinder.C0
		cylinder:SetAttribute("Rest", rest)
		cylinder.C0 = rest * CFrame.Angles(0, 0, math.rad(60 * (shots - 1)))
		tween(cylinder, Combat.FireCooldown * 0.6, { C0 = rest * CFrame.Angles(0, 0, math.rad(60 * shots)) })
	end
end

local function showRevolver(item: Instance)
	local gun = (item :: Model):Clone()
	gun.Name = "Revolver"
	Charm.hang(gun, player, item.Name)
	for _, d in gun:GetDescendants() do
		if d:IsA("BasePart") then d.CanCollide, d.CanQuery, d.CanTouch = false, false, false end
	end
	(gun.PrimaryPart :: BasePart).Anchored = true
	model, firedAt = gun, -math.huge
	gun:PivotTo(gunFrame())
	gun.Parent = stage
	local mine = showing
	task.delay(FIRST_SHOT_DELAY, function()
		if showing == mine and isOpen then fire() end
	end)
end

local function showElimination(item: Instance)
	local mine = showing
	local life = (require(item :: ModuleScript) :: any).life :: number
	task.spawn(function()
		while showing == mine and isOpen do
			local victim = newCharacter(assets.Characters.Cowboy, false)
			task.wait(0.7)
			if showing ~= mine or not isOpen then break end
			-- They turn to whoever shot them: almost from the camera, so you see their face. A little from the right, or Blowback lands behind the panel.
			local killer = STAGE + base:VectorToWorldSpace(Vector3.new(2.5, 0, 10))
			dying = require(effects.DeathEffects :: ModuleScript).play(victim, killer, item.Name)
			task.wait(life + 0.6)
			victim:Destroy()
		end
	end)
end

local function render(deltaTime: number)
	local camera = Workspace.CurrentCamera
	if not isOpen or camera == nil then return end
	local spec = TABS[tab]

	if dragging == nil then
		yaw += yawSpeed * deltaTime
		yawSpeed *= math.exp(-4 * deltaTime)
	end
	if stick.Magnitude > 0.15 then
		yaw -= stick.X * STICK_SPEED * deltaTime
		pitch += stick.Y * STICK_SPEED * deltaTime
		touchedAt = os.clock()
	end
	pitch = math.clamp(pitch, spec.pitch.Min, spec.pitch.Max)
	-- A slow sway while nobody is turning it, fading in so it never jumps.
	local rest = math.clamp((os.clock() - touchedAt - 1.5) / 2, 0, 1)
	local sway = math.sin((os.clock() - touchedAt) * 0.7) * 0.14 * rest

	-- Put STAGE in the middle of the Preview area, far enough back for the item to fit in it.
	local view = camera.ViewportSize
	local area = canvas.Preview
	local size, middle = area.AbsoluteSize, area.AbsolutePosition + area.AbsoluteSize / 2 - menu.AbsolutePosition + (view - menu.AbsoluteSize) / 2 -- the view leaves out a phone's notch, the menu doesn't
	local tan = math.tan(math.rad(FIELD_OF_VIEW / 2))
	local distance = math.max(spec.fit.X / (size.X / view.Y), spec.fit.Y / (size.Y / view.Y)) / (2 * tan)
	if tab == "Revolvers" and model then distance *= (model:GetAttribute("Fit") or 1) :: number end
	local gone = os.clock() - holsterAt -- away while its picture flies, then it grows back
	if gone < UiMotion.HolsterTime + UiMotion.HolsterBack then
		local u = math.max((gone - UiMotion.HolsterTime) / UiMotion.HolsterBack, 0) - 1
		distance /= math.max(1 + 2.7 * u ^ 3 + 1.7 * u ^ 2, 0.02)
	end
	local studs = 2 * distance * tan / view.Y -- per pixel
	local offset = Vector3.new((middle.X - view.X / 2) * studs, (view.Y / 2 - middle.Y) * studs, -distance)
	local orbit = CFrame.new(STAGE) * base * CFrame.Angles(0, yaw + sway, 0) * CFrame.Angles(pitch, 0, 0)
	local cameraCFrame = orbit * CFrame.new(-offset)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = cameraCFrame
	camera.Focus = CFrame.new(STAGE)
	local tall = 2 * BACKDROP_DISTANCE * tan * math.max(1, menu.AbsoluteSize.X / view.Y * 9 / 16) * 1.1 -- covers any screen shape, notch included
	backdrop.Size = Vector3.new(tall * 16 / 9, tall, 0.1)
	backdrop.CFrame = cameraCFrame * CFrame.new(0, 0, -BACKDROP_DISTANCE) * CFrame.Angles(0, math.pi, 0)
	if tab == "Revolvers" and model then model:PivotTo(gunFrame()) end

	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
end

---------------------------------------------------------------- menu

local function folderOf(name: string): any
	return if name == "Revolvers" then assets.Revolvers elseif name == "Characters" then assets.Outfits else effects.DeathEffects
end

local function tabOf(item: Instance): string
	return if item.Parent == assets.Revolvers then "Revolvers" elseif item.Parent == assets.Outfits then "Characters" else "Eliminations"
end

local function items(name: string): { Instance }
	local list = {}
	if pack then
		for _, gift in Products.items[pack].gives do table.insert(list, folderOf(gift[1])[gift[2]]) end
		return list
	end
	local folder = folderOf(name)
	for _, item in folder:GetChildren() do -- someone else's gift stays hidden
		if item:GetAttribute("OnlyFor") == nil or Owned.get(player, name, item.Name) then table.insert(list, item) end
	end
	-- What you wear, then what you own, then the rest; the rarest first in each.
	local place: { [Instance]: number } = {}
	for _, item in list do
		local mine = if equipped[name] == item.Name then 2 elseif Owned.get(player, name, item.Name) ~= false then 1 else 0
		place[item] = -mine * 100000 - (RANK[info(item, "Rarity", "Common")] or 1) * 10000 + ((item:GetAttribute("Order") or 100) :: number)
	end
	table.sort(list, function(a, b)
		return if place[a] == place[b] then a.Name < b.Name else place[a] < place[b]
	end)
	return list
end

-- An outfit in the colours of the side you are on.
local function dressed(outfit: Instance): Model
	local character = player.Character
	return Outfits.model(outfit.Name, (character and character:GetAttribute("Side") or "Cowboy") :: string)
end

-- Not won or bought yet (LoadoutService). It can be looked at, not worn.
local function locked(item: Instance): boolean
	return Owned.get(player, tabOf(item), item.Name) == false
end

-- The picture and name of what you wear, on each tab.
local function showWorn()
	if os.clock() - holsterAt < UiMotion.HolsterTime then return end -- it is still on its way there
	for name, itemName in equipped do
		local button, item = canvas.Tabs[name], folderOf(name):FindFirstChild(itemName)
		if item == nil or button:GetAttribute("Shows") == itemName then continue end
		button:SetAttribute("Shows", itemName)
		button.Worn.Text = info(item, "DisplayName", itemName)
		button.Picture.UIGradient.Color = gradient(info(item, "Rarity", "Common"))
		LoadoutController.picture(button.Picture, item)
	end
end

local function refresh()
	showWorn()
	for item, card in cards do
		local have = if item.Parent == assets.Revolvers and pack == nil then Owned.copies(player, item.Name) else 0
		card.Copies.Visible, card.Copies.Label.Text = have > 1, "x" .. have
		local shut = locked(item)
		local light = if shut then LOCKED else Color3.new(1, 1, 1)
		card.Lock.Visible = shut
		card.BackgroundColor3, card.Icon.ImageColor3, card.Viewport.ImageColor3 = light, light, light
		card.Ring.Visible = item == selected
		card.Check.Visible = equipped[tabOf(item)] == item.Name
	end
	local worn = selected ~= nil and equipped[tab] == selected.Name
	local label = canvas.Equip.Top.Label :: TextLabel
	local from = if selected and pack == nil and locked(selected) then source(tab, selected.Name) else nil
	label.Text = if worn then "Equipped" elseif selected == nil or not locked(selected) then "Equip" elseif pack then RobuxPrice.text(pack) else "Locked"
	canvas.Equip.Top.Face.BackgroundColor3 = if worn then Color3.fromHex("a8a8a8") else Color3.new(1, 1, 1) -- dimmed: nothing left to do
	canvas.Equip.Visible, canvas.Get.Visible, canvas.Where.Visible = from == nil, from ~= nil, from ~= nil
	if from then
		local top = canvas.Get.Top
		top.Label.Text, top.Icon.Image, canvas.Where.Text = from.label, from.icon, from.note
		top.Icon.Level.Visible, top.Icon.Level.Text = from.level ~= nil, tostring(from.level) -- on the empty badge
	end
	canvas.Fire.Visible = tab == "Revolvers"
	canvas.Fire.Position = if from then canvas.Fire:GetAttribute("Beside") else firePlace
	canvas.Mastery.Visible = tab == "Revolvers" and selected ~= nil and not locked(selected) and inLobby() and pack == nil
	local sell = canvas.Sell
	sell.Visible = tab == "Revolvers" and selected ~= nil and pack == nil and Owned.copies(player, selected.Name) > 1
	if sell.Visible then
		local sure = os.clock() < sureUntil
		sell.Top.Label.Text = if sure then "Sure?" else "Sell 1"
		sell.Top.Stars.Text = "+" .. CaseOdds.sellPrice((selected :: Instance).Name)
	end
end

-- One extra copy, for Stars. Asks first: the button says "Sure?" for a moment.
local function sell()
	local gun = selected
	if gun == nil then return end
	if os.clock() < sureUntil then
		sureUntil = 0
		StarsMoment.from(canvas.Sell)
		Remotes.get("SellGun"):FireServer(gun.Name)
	else
		sureUntil = os.clock() + Cases.SellConfirm
		task.delay(Cases.SellConfirm, refresh)
	end
	refresh()
end

local function select(item: Instance)
	selected, tab, sureUntil = item, tabOf(item), 0
	local rarity = info(item, "Rarity", "Common")
	canvas.ItemName.Text = info(item, "DisplayName", item.Name)
	canvas.Description.Text = info(item, "Description", "")
	canvas.Rarity.Label.Text = rarity
	Metal.dress(canvas.ItemName, rarity, true)
	Metal.glint(canvas.ItemName)
	canvas.Rarity.UIGradient.Color = gradient(rarity)
	refresh()

	clearPreview()
	yaw, pitch, yawSpeed, touchedAt = TABS[tab].view.X, TABS[tab].view.Y, 0, os.clock()
	local wide = TABS[tab].floor -- the podium's width in studs, for tabs that need one
	floor.Parent = if wide then Workspace else nil
	if wide then
		floor.Size, floor.Top.Size = Vector3.new(6, wide, wide), Vector3.new(0.3, wide * 0.94, wide * 0.94)
		floor.CFrame = CFrame.new(STAGE - Vector3.yAxis * (FLOOR_DROP + 3.05)) * CFrame.Angles(0, 0, math.pi / 2)
		floor.Top.CFrame = CFrame.new(STAGE - Vector3.yAxis * (FLOOR_DROP + 0.15)) * CFrame.Angles(0, 0, math.pi / 2)
	end
	if tab == "Revolvers" then
		showRevolver(item)
	elseif tab == "Characters" then
		model = newCharacter(dressed(item), true)
	else
		showElimination(item)
	end
end

-- Items without a picture show the model itself.
local function fillViewport(viewport: ViewportFrame, item: Instance)
	viewport:ClearAllChildren()
	local prop = item:GetAttribute("CardModel")
	local source = if type(prop) == "string" then effects[prop] elseif item:IsA("Model") then item elseif item:IsA("Configuration") then dressed(item) else assets.Characters.Cowboy
	local copy = source:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	local tilt = item:GetAttribute("CardTilt")
	copy:PivotTo(CFrame.identity)
	if typeof(tilt) == "Vector3" then copy:PivotTo(CFrame.Angles(math.rad(tilt.X), math.rad(tilt.Y), math.rad(tilt.Z))) end
	copy.Parent = viewport
	local middle, size = copy:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local direction = Vector3.new(-0.35, 0.18, -1).Unit
	-- An outfit from the hat to the belt, so its details can be seen; anything else whole.
	local bust = item:IsA("Configuration")
	local target = middle.Position + (if bust then Vector3.yAxis * size.Y * 0.2 else Vector3.zero)
	camera.CFrame = CFrame.lookAt(target + direction * (size.Magnitude * (if bust then 1.05 else 1.7)), target)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

-- place: a card, or the picture of a tab.
function LoadoutController.picture(place: any, item: Instance)
	local icon = item:GetAttribute("Icon")
	place.Icon.Visible = type(icon) == "string"
	place.Viewport.Visible = not place.Icon.Visible
	if type(icon) == "string" then place.Icon.Image = icon else fillViewport(place.Viewport, item) end
end

-- What the server says you wear, whenever it says so.
local function readEquipped()
	for name in equipped do
		local worn = player:GetAttribute("Equipped" .. name)
		if type(worn) == "string" then equipped[name] = worn end
	end
	if isOpen then refresh() end
end

-- What was just put on flies from the left into its category button.
local function holster()
	local item, place = selected, canvas.Tabs[tab].Picture
	if item == nil or not isOpen or pack or equipped[tab] ~= item.Name or GuiService.ReducedMotionEnabled then return end
	local card, preview = cards[item], canvas.Preview
	if card == nil then return end
	local picture = (if card.Icon.Visible then card.Icon else card.Viewport):Clone()
	local shape = card.Icon.AbsoluteSize.X / math.max(card.Icon.AbsoluteSize.Y, 1)
	local tall = preview.AbsoluteSize.Y * 0.95
	local from = preview.AbsolutePosition + preview.AbsoluteSize / 2
	local to = place.AbsolutePosition + place.AbsoluteSize / 2
	holsterAt = os.clock()
	Juice.fly(picture, from, from:Lerp(to, 0.5) - Vector2.yAxis * tall * 0.55, place, 0, UiMotion.HolsterTime, Vector2.new(tall * shape, tall), 0.24, 360, function()
		if not isOpen then return end
		holsterAt = math.min(holsterAt, os.clock() - UiMotion.HolsterTime) -- the last frame may come a little early
		refresh()
		Juice.bump(canvas.Tabs[tab])
		Juice.stars(place)
	end)
end

local function equip()
	if selected == nil or equipped[tab] == nil or equipped[tab] == selected.Name then return end
	if locked(selected) then
		if pack then Remotes.get("BuyItem"):FireServer(pack) end
		return
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = remotes and remotes:FindFirstChild("Equip")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(tab, selected.Name)
	else
		equipped[tab] = selected.Name
		refresh()
	end
end

-- Puts the cards of the chosen rarity in rows. Sizes are fractions of the Row, from the template's attributes.
local function layout()
	local row = canvas.Row :: ScrollingFrame
	local template = gui.Templates.Card
	local room = if pack then 2.5 else 1 -- a pack's cards are bigger, and so are their outlines
	local gap, edge = (template:GetAttribute("Gap") :: Vector2) * room, (template:GetAttribute("Edge") :: Vector2) * room -- edge: room for the selected card's outline
	local columns = if pack then 2 else template:GetAttribute("Columns") :: number
	local height = (template:GetAttribute("Height") :: number) * (template:GetAttribute("Columns") :: number) / columns
	local width = (1 - 2 * edge.X - (template:GetAttribute("Bar") :: number) - (columns - 1) * gap.X) / columns

	local list, have = {}, 0
	for _, item in shown do
		Juice.rest(cards[item])
		local fits = filter == "All" or info(item, "Rarity", "Common") == filter
		cards[item].Visible = fits
		if not fits then continue end
		table.insert(list, item)
		if not locked(item) then have += 1 end
	end
	local total = math.max(1, math.ceil(#list / columns) * (height + gap.Y) - gap.Y + 2 * edge.Y)
	row.CanvasSize = UDim2.fromScale(0, total * row.Size.Y.Scale) -- measured against the row's parent
	row.CanvasPosition = Vector2.zero
	for i, item in list do
		local across, down = (i - 1) % columns, (i - 1) // columns
		cards[item].Size = UDim2.fromScale(width, height / total)
		cards[item].Position = UDim2.fromScale(edge.X + across * (width + gap.X), (edge.Y + down * (height + gap.Y)) / total)
		cards[item].LayoutOrder = i
	end

	canvas.OwnedCount.Text = `{have} / {#list} owned`
	for _, button in canvas.Filters:GetChildren() do
		local on = button.Name == filter
		button.Lit.Visible = on
		button.Label.TextColor3 = if on then Color3.new(1, 1, 1) else button:GetAttribute("Off")
	end
end

-- After the cards changed: they come in one after another. side: 1 = from the right.
local function moveCards(way: string, side: number)
	local list = {}
	for _, card in cards do table.insert(list, card) end
	Juice.cards(list, canvas.Row, way, side)
end

local function showTab(name: string)
	tab, filter = name, "All"
	for _, card in cards do card:Destroy() end
	table.clear(cards)
	for _, part in { "Tabs", "Case", "Heading", "OwnedCount", "Filters" } do canvas[part].Visible = pack == nil end
	canvas.Heading.Text = name
	for _, button in canvas.Tabs:GetChildren() do
		local on = button.Name == name
		button.Lit.Visible = on
		button.Label.TextColor3 = if on then Color3.new(1, 1, 1) else Color3.fromHex("dcb894")
	end

	local list = items(name)
	shown = list
	local rarities: { [string]: boolean } = { All = true }
	for _, item in list do
		local card = gui.Templates.Card:Clone()
		local rarity = info(item, "Rarity", "Common")
		rarities[rarity] = true
		card.Name = item.Name
		card.UIGradient.Color = gradient(rarity)
		card.Label.Text = info(item, "DisplayName", item.Name)
		LoadoutController.picture(card, item)
		card.Activated:Connect(function()
			select(item)
			Juice.picked(card, RARITY[rarity] or RARITY.Common, rarity)
		end)
		card.Parent = canvas.Row
		cards[item] = card
	end
	local squeeze = if rarities.Secret then canvas.Filters:GetAttribute("Squeeze") :: number else 1 -- its button has no room of its own
	for _, button in canvas.Filters:GetChildren() do
		local home = button:GetAttribute("Home") :: Vector2 -- where it starts, and how wide it is
		button.Position, button.Size = UDim2.fromScale(home.X * squeeze, 0), UDim2.fromScale(home.Y * squeeze, 1)
		button.Visible = rarities[button.Name] == true
	end
	layout()

	local first = list[1]
	for _, item in list do
		if item.Name == equipped[name] and pack == nil then first = item end
	end
	if first then select(first) end
end

local menuInput: InputContext
local whenClosed: (() -> ())? = nil

local function setOpen(open: boolean)
	if open == isOpen then return end
	isOpen = open
	menuInput.Enabled = open
	menu.Visible = open
	backdropGui.Enabled = open
	GuiService.TouchControlsEnabled = not open
	local crosshair = player.PlayerGui:FindFirstChild("Crosshair")
	if crosshair and crosshair:IsA("ScreenGui") then crosshair.Enabled = not open end
	if open then
		backdrop.Parent = Workspace
		showTab(tab)
		GuiService.SelectedObject = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then (if canvas.Get.Visible then canvas.Get else canvas.Equip) else nil
	else
		clearPreview()
		backdrop.Parent, floor.Parent, dragging = nil, nil, nil
		pack, canvas.Title.Text = nil, "Loadout"
		GuiService.SelectedObject = nil
		local back = whenClosed
		whenClosed = nil
		if back then back() end
	end
end

-- From the HUD, or to look at one item. closed: runs once when the menu closes again. rarity: the filter to start with.
function LoadoutController.openMenu(newTab: string?, itemName: string?, closed: (() -> ())?, rarity: string?)
	if newTab then tab = newTab end
	setOpen(true)
	whenClosed = closed
	if rarity then
		filter = rarity
		layout()
	end
	for item, card in cards do
		if item.Name ~= itemName then continue end
		select(item)
		local row, edge = canvas.Row, gui.Templates.Card:GetAttribute("Edge") :: Vector2
		row.CanvasPosition = Vector2.new(0, card.AbsolutePosition.Y - row.AbsolutePosition.Y + row.CanvasPosition.Y - edge.Y * row.AbsoluteSize.Y)
	end
end
-- From the shop: only what is in one pack, with its price on the button. closed: runs once when the menu closes again.
function LoadoutController.openPack(id: string, title: string, closed: () -> ())
	setOpen(false)
	pack, tab, canvas.Title.Text = id, Products.items[id].gives[1][1], title
	setOpen(true)
	whenClosed = closed
end
function LoadoutController.closeMenu()
	whenClosed = nil
	setOpen(false)
end

local function newAction(context: InputContext, name: string, kind: Enum.InputActionType, keys: { Enum.KeyCode }): InputAction
	local action = Instance.new("InputAction")
	action.Name, action.Type = name, kind
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	return action
end

local function buildInput()
	local always = Instance.new("InputContext")
	always.Name = "LoadoutKey"
	newAction(always, "Toggle", Enum.InputActionType.Bool, { OPEN_KEY }).Pressed:Connect(function()
		if isOpen or inLobby() then setOpen(not isOpen) end -- in a match it is Leave Match (HudController)
	end)
	always.Parent = ReplicatedStorage

	-- While the menu is open this swallows the gameplay keys, so you don't shoot or walk behind it.
	menuInput = Instance.new("InputContext")
	menuInput.Name, menuInput.Priority, menuInput.Sink, menuInput.Enabled = "LoadoutMenu", 5000, true, false
	local K = Enum.KeyCode
	newAction(menuInput, "Block", Enum.InputActionType.Bool, {
		K.W, K.A, K.S, K.D, K.Up, K.Down, K.Left, K.Right, K.Space, K.LeftControl, K.LeftShift, K.Q, K.E, K.C, K.MouseLeftButton, K.ButtonR2, K.ButtonL2,
	})
	newAction(menuInput, "Close", Enum.InputActionType.Bool, { K.ButtonB }).Pressed:Connect(function() setOpen(false) end)
	newAction(menuInput, "Turn", Enum.InputActionType.Direction2D, { K.Thumbstick2 }).StateChanged:Connect(function(value: any) stick = value end)
	menuInput.Parent = ReplicatedStorage
end

local function buildStage()
	local folder = Instance.new("Folder")
	folder.Name = "LoadoutStage"
	folder.Parent = Workspace
	stage = folder

	local sun = Lighting:GetSunDirection() * Vector3.new(1, 0, 1)
	base = if sun.Magnitude > 0.05 then CFrame.lookAlong(Vector3.zero, -sun.Unit) else CFrame.identity

	backdrop = Instance.new("Part")
	backdrop.Name = "LoadoutBackdrop"
	backdrop.Anchored, backdrop.CanCollide, backdrop.CanQuery, backdrop.CanTouch, backdrop.CastShadow = true, false, false, false, false
	backdropGui = gui.Templates.Backdrop:Clone()
	backdropGui.Adornee, backdropGui.Enabled = backdrop, false
	backdropGui.Parent = player.PlayerGui

	-- A round wooden podium with a sand top. Solid and hit by rays, so falling bodies land on it.
	local function disc(name: string, color: Color3): Part
		local part = Instance.new("Part")
		part.Name, part.Shape, part.Color, part.Material = name, Enum.PartType.Cylinder, color, Enum.Material.SmoothPlastic
		part.Anchored, part.CanTouch = true, false
		return part
	end
	floor = disc("LoadoutPodium", Color3.fromHex("a85c26"))
	disc("Top", Color3.fromRGB(216, 186, 128)).Parent = floor

	-- A soft light at the camera, so the side you turn toward you is never dark.
	local eye = Instance.new("Attachment")
	eye.Position = Vector3.new(0, 0, -BACKDROP_DISTANCE)
	eye.Parent = backdrop
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Shadows = 40, 0.6, false
	light.Parent = eye
end

function LoadoutController.start()
	assets = ReplicatedStorage:WaitForChild("Assets")
	effects = assets:WaitForChild("Effects")
	gui = player:WaitForChild("PlayerGui"):WaitForChild("Loadout")
	menu = gui:WaitForChild("Menu")
	canvas = menu:WaitForChild("Canvas")
	buildStage()
	buildInput()

	buttonFx(canvas.Close, function() setOpen(false) end)
	buttonFx(canvas.Fire, fire)
	buttonFx(canvas.Equip, equip)
	firePlace = canvas.Fire.Position
	buttonFx(canvas.Get, function() if selected then LoadoutController.getLocked(tab, selected.Name, filter) end end)
	buttonFx(canvas.Sell, sell)
	buttonFx(canvas.Mastery, function()
		local shown = selected
		if shown == nil then return end
		LoadoutController.closeMenu()
		LoadoutController.openMastery(shown.Name)
	end)
	for name in equipped do
		player:GetAttributeChangedSignal("Equipped" .. name):Connect(function()
			if name == tab and selected and player:GetAttribute("Equipped" .. name) == selected.Name then
				equipped[name] = selected.Name
				holster() -- first: refresh must not show it there yet
			end
			readEquipped()
		end)
	end
	readEquipped()
	player.AttributeChanged:Connect(function(name: string) if isOpen and name == "OwnedVersion" then refresh() end end)
	local function showStars()
		canvas.Coins.Label.Text = tostring(StarsMoment.stars()):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	end
	player:GetAttributeChangedSignal("Stars"):Connect(showStars)
	StarsMoment.changed:Connect(showStars)
	showStars()
	for _, button in canvas.Tabs:GetChildren() do
		button.Activated:Connect(function() 
			if tab == button.Name then return end
			showTab(button.Name)
			moveCards(Juice.pick("Cards", CARD_WAYS), 1)
		end)
	end
	for _, button in canvas.Filters:GetChildren() do
		button.Activated:Connect(function()
			if filter == button.Name then return end
			local old, way = canvas.Filters[filter], Juice.pick("Cards", CARD_WAYS)
			filter = button.Name
			layout()
			Juice.filter(button, old, way)
			moveCards(way, if button.AbsolutePosition.X > old.AbsolutePosition.X then 1 else -1)
		end)
	end

	-- Dragging anywhere that isn't a button turns the item.
	local last = Vector2.zero
	menu.Drag.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, last, yawSpeed = input, Vector2.new(input.Position.X, input.Position.Y), 0
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local drag = dragging
		if drag == nil or not (input == drag or (input.UserInputType == Enum.UserInputType.MouseMovement and drag.UserInputType == Enum.UserInputType.MouseButton1)) then return end
		local now = Vector2.new(input.Position.X, input.Position.Y)
		local moved = (now - last) * DRAG_SPEED * 900 / menu.AbsoluteSize.Y
		last, touchedAt = now, os.clock()
		yaw -= moved.X
		pitch -= moved.Y
		yawSpeed = math.clamp(-moved.X * 30, -6, 6) -- keeps spinning a little after letting go
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == dragging then dragging = nil end
	end)

	-- After CameraController (+1) and before the skins' moving parts (+4).
	RunService:BindToRenderStep("Loadout", Enum.RenderPriority.Camera.Value + 3, render)
	-- Or a gun or an outfit is grey the first time. One by one, after everything you need sooner.
	local assets = (ReplicatedStorage :: any).Assets
	Downloads.later(Downloads.MENUS, { gui, backdropGui })
	Downloads.later(Downloads.GAME, { assets.Effects.Coffin }) -- a death's, like DeathProps
	for _, folder in { assets.Effects.DeathProps, assets.Characters, assets.Revolvers, assets.Effects.Skins } do
		Downloads.later(Downloads.GAME, folder:GetChildren())
	end
end

return LoadoutController
