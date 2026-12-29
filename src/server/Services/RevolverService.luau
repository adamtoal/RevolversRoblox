--!strict
-- Puts the player's equipped revolver skin in each match character's right hand when it spawns (docs/ASSETS.md):
-- clone the skin into the character, then a Motor6D named "Frame" in RightHand.
-- Server only, outside the simulation: the gun is attached once per spawn and never changes during play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Charm = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Charm") :: ModuleScript)
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService") :: ModuleScript)

local RevolverService = {}

local function attach(character: Model?)
	if character == nil then return end
	-- Only characters spawned into a match get a gun (SpawnService sets Armed); the lobby is unarmed.
	if character:GetAttribute("Armed") ~= true then return end
	local hand = character:WaitForChild("RightHand", 10) :: BasePart?
	local handGrip = hand and hand:WaitForChild("RightGripAttachment", 10) :: Attachment?
	if hand == nil or handGrip == nil then
		warn(`[RevolverService] {character.Name} has no RightHand/RightGripAttachment; is the game set to R15?`)
		return
	end
	if character:FindFirstChild("Revolver") then return end

	-- The skin the player has equipped (LoadoutService), read at spawn: a change shows from the next spawn.
	local player = Participants.fromCharacter(character)
	local skin = if player then LoadoutService.equipped(player, "Revolvers") else "Base"
	local skins = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Revolvers")
	local template = skins:FindFirstChild(skin) :: Model?
	if template == nil then
		warn(`[RevolverService] Missing ReplicatedStorage.Assets.Revolvers.{skin}`)
		return
	end

	local revolver = template:Clone()
	revolver.Name = "Revolver"
	revolver:SetAttribute("Skin", skin) -- the death copy (DeathEffects) draws the same gun
	local frame = revolver:FindFirstChild("Frame") :: BasePart
	local grip = frame:FindFirstChild("Grip") :: Attachment

	local motor = Instance.new("Motor6D")
	motor.Name = "Frame"
	motor.Part0 = hand
	motor.Part1 = frame
	motor.C0 = handGrip.CFrame
	motor.C1 = grip.CFrame

	if player then Charm.hang(revolver, player, skin) end

	-- Place it in the hand before parenting so it doesn't flash at the template's position.
	revolver:PivotTo(hand.CFrame * motor.C0 * motor.C1:Inverse() * frame.CFrame:ToObjectSpace(revolver:GetPivot()))
	revolver.Parent = character
	motor.Parent = hand
end

local function onAdded(who: Participants.Participant)
	Participants.characterAdded(who):Connect(attach)
	attach(Participants.character(who))
end

function RevolverService.start()
	Participants.onAdded(onAdded)
end

return RevolverService
