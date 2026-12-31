--!strict
-- The "You were eliminated by:" poster (UI: adamtoal): the killer's character, name, revolver skin and a wax seal in
-- their team's colour. In the Bounty mode your own bounty, before and after, instead of the skin and the seal. Shows from just after you die until you respawn. Drives the hand-built StarterGui.EliminatedBy.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Bounty = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bounty") :: ModuleScript)
local Cash = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Cash") :: ModuleScript) :: any
local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits") :: ModuleScript)
local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript) :: any

local WAIT, STAMP_WAIT = 0.35, 0.37 -- seconds from dying to the poster, and from the poster to the seal
local SLAP = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local STAMP = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local TILT = -1.2 -- degrees
local PHONE_HEIGHT, PHONE_SCALE = 560, 1.15
local TEAMS: { [string]: any } = {
	Cowboys = { character = "Cowboy", seal = "rbxassetid://120751873119430" },
	Sheriffs = { character = "Sheriff", seal = "rbxassetid://94652227638010" },
}
-- Where the portrait is taken from, around the character's middle.
local EYE, LOOK_AT = Vector3.new(2.6, 1.9, -10.5), Vector3.new(0, 1.7, 0)

local EliminatedByController = {}

local gui: any, poster: any
local showing = 0 -- counts up, so an older poster's steps never touch a newer one

local function hide()
	showing += 1
	poster.Visible = false
end

local function portrait(killer: any, side: string)
	local world = poster.Photo.World
	world:ClearAllChildren()
	local model = Outfits.model(killer:GetAttribute("EquippedCharacters"), side):Clone()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then part.Anchored = true end
	end
	model.Parent = world
	poster.Photo.CurrentCamera.CFrame = model:GetPivot() * CFrame.lookAt(EYE, LOOK_AT)
end

-- "$900 -> $450", the first crossed out. One line, so the parts follow the width of the numbers.
local function writeBounty()
	local me, line = Players.LocalPlayer, poster.Bounty.Line
	local before, after = (me:GetAttribute("BountyBefore") or 0) :: number, Bounty.of(me)
	local lost = before > after
	Cash.write(line.Before, before, "Cash")
	Cash.write(line.After, after, if lost then "Loss" else "Cash")
	line.Before.Visible, line.Arrow.Visible = lost, lost
end

local function show(killer: any)
	hide()
	local mine = showing
	local team = TEAMS[Participants.team(killer) or ""]
	local revolvers = (ReplicatedStorage :: any).Assets.Revolvers
	local gun = revolvers:FindFirstChild(killer:GetAttribute("EquippedRevolvers") or "Base") or revolvers.Base

	poster.PlayerName.Text = Participants.displayName(killer)
	poster.Gun.Image = gun:GetAttribute("Icon") or ""
	poster.GunName.Text = gun:GetAttribute("DisplayName")
	poster.Photo.Visible = team ~= nil
	poster.Seal.Visible = false
	local bounties = Bounty.on()
	poster.Bounty.Visible, poster.Gun.Visible, poster.GunName.Visible = bounties, not bounties, not bounties
	if team then
		portrait(killer, team.character)
		poster.Seal.Image = TEAMS[Participants.colors(killer) or ""].seal
	end

	task.wait(WAIT)
	if showing ~= mine then return end
	if bounties then writeBounty() end -- by now the server's numbers are here
	poster.UIScale.Scale, poster.Rotation = 1.45, 6
	poster.Visible = true
	TweenService:Create(poster.UIScale, SLAP, { Scale = 1 }):Play()
	TweenService:Create(poster, SLAP, { Rotation = TILT }):Play()

	task.wait(STAMP_WAIT)
	if showing ~= mine or team == nil or bounties then return end
	poster.Seal.UIScale.Scale, poster.Seal.ImageTransparency = 2, 1
	poster.Seal.Visible = true
	TweenService:Create(poster.Seal.UIScale, STAMP, { Scale = 1 }):Play()
	TweenService:Create(poster.Seal, STAMP, { ImageTransparency = 0 }):Play()
end

function EliminatedByController.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("EliminatedBy")
	poster = gui:WaitForChild("Poster")
	-- A ViewportFrame's camera has to be made here: the link to one isn't kept in StarterGui.
	local camera = Instance.new("Camera")
	camera.FieldOfView = poster.Photo:GetAttribute("FieldOfView")
	camera.Parent = poster.Photo
	poster.Photo.CurrentCamera = camera

	local size = poster.Size
	local function fit()
		local scale = if gui.Root.AbsoluteSize.Y < PHONE_HEIGHT then PHONE_SCALE else 1
		poster.Size = UDim2.fromScale(size.X.Scale * scale, size.Y.Scale * scale)
	end
	gui.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- Hidden whenever the scoreboard is: behind the Loadout menu and the winner screen.
	local scoreboard = playerGui:WaitForChild("Scoreboard") :: any
	local function cover() gui.Enabled = scoreboard.Enabled end
	scoreboard:GetPropertyChangedSignal("Enabled"):Connect(cover)
	cover()

	player.CharacterAdded:Connect(hide)
	-- Ready before the first death.
	-- Real image objects, because plain ID strings fail to load.
	local images: { Instance } = { poster }
	for _, team in TEAMS do
		local seal = Instance.new("ImageLabel")
		seal.Image = team.seal
		table.insert(images, seal)
	end
	Downloads.later(Downloads.MATCH, images)
	Remotes.get("Eliminated").OnClientEvent:Connect(function(killer: any, victim: any)
		if victim == player and killer then show(killer) end
	end)
end

return EliminatedByController
