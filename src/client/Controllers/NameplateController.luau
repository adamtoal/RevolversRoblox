--!strict
-- Names above heads (UI: adamtoal). Drives the hand-built StarterGui.Nameplates.Templates.Plate; the look lives there.
-- Plain UI that follows the heads, not BillboardGuis: those get blurred by the depth of field and cut off by trees.
--   Lobby: everyone's name, close by.
--   The colours of a match can be changed in the settings, together with the outlines.
--   Match, teammates: blue name and team icon, also through walls; far away only the icon.
--   Match, enemies: only the name, in red, and only while this camera really sees them, so it never gives anyone away.
--   Bounty mode: the leader also has a poster and their bounty over the name, from any distance, but not through walls.
--   Dead, or after the match: nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Bounty = require(Shared:WaitForChild("Bounty") :: ModuleScript)
local Standings = require(Shared:WaitForChild("Standings") :: ModuleScript)
local Settings = require(Shared:WaitForChild("Config"):WaitForChild("Settings") :: ModuleScript) :: any
local Cash = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Cash") :: ModuleScript) :: any
local inLobby = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("InLobby") :: ModuleScript) :: any

local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any

local LOBBY_RANGE, ENEMY_RANGE, NAME_RANGE = 45, 110, 70 -- studs; NAME_RANGE: farther teammates show only their icon
local FADE_BAND = 12 -- studs before the end of a range in which it fades
local LOOK_EVERY = 0.1 -- seconds between checks if an enemy is in sight
local IN, OUT = 10, 6 -- how fast a plate appears and disappears
local ABOVE = 1.85 -- studs over the middle of the head: clear of the hat
local SMALLEST = 0.75 -- plate size at the end of its range; 1 up close
local TEAMMATE = 0.12 -- how see-through a teammate's plate is
local NEUTRAL = Color3.fromRGB(255, 246, 232)
local ENEMY: Color3, MATE: Color3 -- from the settings, whichever team you are on, like the outlines

local NameplateController = {}

type Plate = { gui: any, scale: UIScale, alpha: number, seen: boolean, lookAt: number, wasAllied: boolean }

local names = true -- the setting; the leader's poster stays without it
local plates: { [Participants.Participant]: Plate } = {} -- cleared on leave
local rays = RaycastParams.new()
rays.FilterType, rays.RespectCanCollide = Enum.RaycastFilterType.Exclude, true

local function near(distance: number, range: number): number
	return math.clamp((range - distance) / FADE_BAND, 0, 1)
end

-- Can the camera see this body? The head or the chest is enough.
local function inSight(camera: Camera, character: Model, head: BasePart): boolean
	local bodies: { Instance } = {}
	for _, who in Participants.all() do
		local body = Participants.character(who)
		if body then table.insert(bodies, body) end
	end
	rays.FilterDescendantsInstances = bodies
	local from = camera.CFrame.Position
	if Workspace:Raycast(from, head.Position - from, rays) == nil then return true end
	local chest = character:FindFirstChild("UpperTorso") :: BasePart?
	return chest ~= nil and Workspace:Raycast(from, chest.Position - from, rays) == nil
end

function NameplateController.start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("Nameplates") :: any
	local templates = gui:WaitForChild("Templates")

	PlayerSettings.follow("Names", function(on: boolean) names = on end)
	PlayerSettings.follow("EnemyColor", function(picked: number) ENEMY = Color3.fromHex(Settings.EnemyColors[picked].Name) end)
	PlayerSettings.follow("TeamColor", function(picked: number) MATE = Color3.fromHex(Settings.TeamColors[picked].Name) end)
	Participants.onRemoved(function(who)
		local plate = plates[who]
		if plate then plate.gui:Destroy() end
		plates[who] = nil
	end)

	RunService:BindToRenderStep("Nameplates", Enum.RenderPriority.Last.Value, function(dt) -- after every camera change
		local camera = Workspace.CurrentCamera
		if camera == nil then return end
		local now, lobby, state = os.clock(), inLobby(), Round.state()
		local leader = if Bounty.on() and state == "Playing" and not lobby then Standings.leader() else nil
		for _, who in Participants.all() do
			if who == Players.LocalPlayer then continue end
			local plate = plates[who]
			if plate == nil then
				local new = templates.Plate:Clone()
				local scale = Instance.new("UIScale")
				scale.Parent = new
				plate = { gui = new, scale = scale, alpha = 0, seen = false, lookAt = now + math.random() * LOOK_EVERY, wasAllied = false }
				plate.gui.Parent = gui
				plates[who] = plate
			end
			local character = Participants.character(who)
			local head = character and character:FindFirstChild("Head") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local content = plate.gui
			if character == nil or character.Parent == nil or head == nil or humanoid == nil or humanoid.Health <= 0 or state == "Ended" then
				plate.alpha, plate.seen, content.Visible = 0, false, false -- at once: a name means alive
				continue
			end

			local distance = (head.Position - camera.CFrame.Position).Magnitude
			local team = Participants.team(who)
			local fighting = character:GetAttribute("Armed") == true
			local allied = not lobby and fighting and team ~= nil and Players.LocalPlayer.Team ~= nil and not Participants.enemies(Players.LocalPlayer, who)
			local wanted, name, leads = 0, 1, who == leader
			if lobby then
				wanted = if fighting then 0 else near(distance, LOBBY_RANGE)
			elseif allied then
				wanted, name = 1 - TEAMMATE, near(distance, NAME_RANGE)
			elseif fighting then
				if now >= plate.lookAt then
					plate.lookAt = now + LOOK_EVERY
					plate.seen = (leads or distance < ENEMY_RANGE) and inSight(camera, character, head)
				end
				wanted = if plate.seen then (if leads then 1 else near(distance, ENEMY_RANGE)) else 0
				if leads then name = near(distance, ENEMY_RANGE) end
			end
			if not names then
				name = 0
				if not leads then wanted = 0 end
			end
			if allied ~= plate.wasAllied then plate.alpha, plate.wasAllied = 0, allied end
			plate.alpha += (wanted - plate.alpha) * (1 - math.exp(-(if wanted > plate.alpha then IN else OUT) * dt))

			local at, onScreen = camera:WorldToViewportPoint(head.Position + Vector3.yAxis * ABOVE)
			content.Visible = onScreen and plate.alpha > 0.02
			if not content.Visible then continue end
			content.Position = UDim2.fromOffset(at.X, at.Y)
			content.ZIndex = -math.round(distance) -- nearer ones in front
			plate.scale.Scale = math.max(1 - (1 - SMALLEST) * distance / ENEMY_RANGE, SMALLEST)
			local color = if lobby then NEUTRAL elseif allied then MATE else ENEMY
			content.Title.Text, content.Title.TextColor3 = Participants.displayName(who), color
			local shown = name * plate.alpha
			content.Title.TextTransparency, content.Title.UIStroke.Transparency = 1 - shown, 1 - shown * shown -- the edge goes first
			content.Wanted.Visible = leads
			if leads then
				local poster, money = content.Wanted.Poster, content.Wanted.Money
				Cash.count(money, Bounty.of(who), "Cash")
				poster.ImageTransparency, money.TextTransparency, money.UIStroke.Transparency = 1 - plate.alpha, 1 - plate.alpha, 1 - plate.alpha ^ 2
			end
			content.Icon.Visible, content.Icon.ImageTransparency = allied, 1 - plate.alpha
			if allied then content.Icon.Image = templates:GetAttribute(team) or "" end
		end
	end)
end

return NameplateController
