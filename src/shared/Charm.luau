--!strict
-- Hangs a charm under a gun (gun mastery): the bracket fixed to the gun's Frame, and the charm from its loop with a Weld `Hang`,
-- which CharmController swings. The meshes: ReplicatedStorage.Assets.Charms. Massless, touches nothing: only looks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charms = require(script.Parent:WaitForChild("Config"):WaitForChild("Charms") :: ModuleScript)
local Mastery = require(script.Parent:WaitForChild("Mastery") :: ModuleScript)

local Charm = {}

local function weld(frame: BasePart, part: BasePart, at: CFrame)
	local hang = Instance.new("Weld")
	hang.Name, hang.Part0, hang.Part1 = "Hang", frame, part
	hang.C0, hang.C1 = at, part.PivotOffset
	part:PivotTo(frame.CFrame * at) -- with the sheet on it
	hang.Parent = part
end

-- Shows the kills, if this gun has the badge.
function Charm.count(gun: Instance, kills: number)
	local badge = gun:FindFirstChild("Charm")
	local plate = badge and badge:FindFirstChild("Plate") :: any
	if plate then plate.Gui.Kills.Text = tostring(kills) end
end

-- What this player hung from this gun, or nothing. `gun` is a fresh copy of the model.
function Charm.hang(gun: Instance, who: Instance, skin: string)
	local kills, id = Mastery.get(who, skin)
	local frame = gun:FindFirstChild("Frame") :: BasePart?
	local meshes = (ReplicatedStorage :: any).Assets:FindFirstChild("Charms")
	local mesh = id and meshes and meshes:FindFirstChild(id)
	if frame == nil or mesh == nil then return end
	local bracket, charm = meshes.Bracket:Clone(), mesh:Clone()
	bracket.Name, charm.Name = "CharmBracket", "Charm"
	local up = gun:GetAttribute("CharmUp") or 0 -- a gun of another shape: how much higher its underside is
	local mount = Charms.Mount + Vector3.new(0, up :: number, 0)
	charm:SetAttribute("Up", up)
	weld(frame, bracket, mount * CFrame.Angles(0, math.pi / 2, 0))
	weld(frame, charm, mount * CFrame.Angles(0, math.rad(Charms.Yaw), 0))
	charm:AddTag("Charm")
	bracket.Parent, charm.Parent = gun, gun
	Charm.count(gun, kills)
end

return Charm
