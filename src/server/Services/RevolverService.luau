--!strict
-- Puts a revolver in each match character's right hand when it spawns, as docs/ASSETS.md describes:
-- clone the skin into the character, then a Motor6D named "Frame" in RightHand.
-- Server only, outside the simulation: the gun is attached once per spawn and never changes during play.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- shortcut: everyone uses Base until Milestone 5 adds owned and equipped skins.
local SKIN = "Base"

local RevolverService = {}

local function attach(character: Model)
	-- Only characters spawned into a match get a gun (SpawnService sets Armed); the lobby is unarmed.
	if character:GetAttribute("Armed") ~= true then return end
	local hand = character:WaitForChild("RightHand", 10) :: BasePart?
	local handGrip = hand and hand:WaitForChild("RightGripAttachment", 10) :: Attachment?
	if hand == nil or handGrip == nil then
		warn(`[RevolverService] {character.Name} has no RightHand/RightGripAttachment; is the game set to R15?`)
		return
	end
	if character:FindFirstChild("Revolver") then return end

	local skins = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Revolvers")
	local template = skins:FindFirstChild(SKIN) :: Model?
	if template == nil then
		warn(`[RevolverService] Missing ReplicatedStorage.Assets.Revolvers.{SKIN}`)
		return
	end

	local revolver = template:Clone()
	revolver.Name = "Revolver"
	local frame = revolver:FindFirstChild("Frame") :: BasePart
	local grip = frame:FindFirstChild("Grip") :: Attachment

	local motor = Instance.new("Motor6D")
	motor.Name = "Frame"
	motor.Part0 = hand
	motor.Part1 = frame
	motor.C0 = handGrip.CFrame
	motor.C1 = grip.CFrame

	-- Place it in the hand before parenting so it doesn't flash at the template's position.
	revolver:PivotTo(hand.CFrame * motor.C0 * motor.C1:Inverse() * frame.CFrame:ToObjectSpace(revolver:GetPivot()))
	revolver.Parent = character
	motor.Parent = hand
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(attach)
	if player.Character then
		task.spawn(attach, player.Character)
	end
end

function RevolverService.start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return RevolverService
