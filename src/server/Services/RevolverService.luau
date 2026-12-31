--!strict
-- Puts the player's equipped revolver skin in each match character's right hand when it spawns (docs/ASSETS.md):
-- clone the skin into the character, then a Motor6D named "Frame" in RightHand.
-- In the saloon it hangs on their right hip in Assets.Holster, only to look at: the model is `Holster.Gun`, never `Revolver`, which
-- means a gun in the hand everywhere else. Another gun from the Loadout goes in at once.
-- Server only, outside the simulation: the gun in the hand is attached once per spawn and never changes during play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Charm = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Charm") :: ModuleScript)
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService") :: ModuleScript)

local RevolverService = {}

-- A copy of the skin someone has equipped, read now: in a match a change shows from the next spawn.
local function newGun(who: Participants.Participant?): (Model?, string)
	local skin = if who then LoadoutService.equipped(who, "Revolvers") else "Base"
	local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Revolvers"):FindFirstChild(skin) :: Model?
	if template == nil then
		warn(`[RevolverService] Missing ReplicatedStorage.Assets.Revolvers.{skin}`)
		return nil, skin
	end
	local gun = template:Clone()
	gun:SetAttribute("Skin", skin) -- the death copy (DeathEffects) and SkinFx draw the same gun
	return gun, skin
end

local function weld(part0: BasePart, part1: BasePart, offset: CFrame)
	local joint = Instance.new("Weld")
	joint.Part0, joint.Part1, joint.C0 = part0, part1, offset
	joint.Parent = part1
end

local function holster(who: Participants.Participant)
	local character = Participants.character(who)
	if character == nil or character:GetAttribute("Armed") ~= false then return end
	local torso = character:WaitForChild("LowerTorso", 10) :: BasePart?
	local gun = newGun(who)
	if torso == nil or gun == nil then return end
	local old = character:FindFirstChild("Holster")
	if old then old:Destroy() end

	local model = (ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Holster") :: Model):Clone()
	local pouch, frame = model.PrimaryPart :: BasePart, gun:FindFirstChild("Frame") :: BasePart
	local hip, seat = model:GetAttribute("Hip") :: CFrame, (pouch:FindFirstChild("Gun") :: Attachment).CFrame
	gun.Name = "Gun"
	-- Placed before parenting, so nothing flashes at the template's position.
	model:PivotTo(torso.CFrame * hip * pouch.CFrame:ToObjectSpace(model:GetPivot()))
	gun:PivotTo(pouch.CFrame * seat * frame.CFrame:ToObjectSpace(gun:GetPivot()))
	weld(pouch, frame, seat)
	weld(torso, pouch, hip)
	gun.Parent = model
	model.Parent = character
end

local function attach(who: Participants.Participant, character: Model?)
	if character == nil then return end
	-- Only characters spawned into a match get a gun in the hand (SpawnService sets Armed).
	if character:GetAttribute("Armed") ~= true then
		holster(who)
		return
	end
	local hand = character:WaitForChild("RightHand", 10) :: BasePart?
	local handGrip = hand and hand:WaitForChild("RightGripAttachment", 10) :: Attachment?
	if hand == nil or handGrip == nil then
		warn(`[RevolverService] {character.Name} has no RightHand/RightGripAttachment; is the game set to R15?`)
		return
	end
	if character:FindFirstChild("Revolver") then return end

	local revolver, skin = newGun(who)
	if revolver == nil then return end
	revolver.Name = "Revolver"
	local frame = revolver:FindFirstChild("Frame") :: BasePart
	local grip = frame:FindFirstChild("Grip") :: Attachment

	local motor = Instance.new("Motor6D")
	motor.Name = "Frame"
	motor.Part0 = hand
	motor.Part1 = frame
	motor.C0 = handGrip.CFrame
	motor.C1 = grip.CFrame

	Charm.hang(revolver, who, skin)

	-- Place it in the hand before parenting so it doesn't flash at the template's position.
	revolver:PivotTo(hand.CFrame * motor.C0 * motor.C1:Inverse() * frame.CFrame:ToObjectSpace(revolver:GetPivot()))
	revolver.Parent = character
	motor.Parent = hand
end

local function onAdded(who: Participants.Participant)
	Participants.characterAdded(who):Connect(function(character: Model?) attach(who, character) end)
	who:GetAttributeChangedSignal("EquippedRevolvers"):Connect(function() holster(who) end)
	attach(who, Participants.character(who))
end

function RevolverService.start()
	Participants.onAdded(onAdded)
end

return RevolverService
