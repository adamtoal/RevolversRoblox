--!strict
-- A character that is only there to look at, with a gun in the hand: for the winners (WinnerScreenController) and the stage in the saloon
-- (LeaderboardController). Move it with Ui/WinnerRig. Returns the character, standing at `at` (its HumanoidRootPart), and the joint of the gun.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Charm") :: ModuleScript)
local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits") :: ModuleScript)
local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)

-- who: whose charm hangs from the gun.
return function(outfit: unknown, side: string, skin: unknown, at: CFrame, who: Participants.Participant?): (any, Motor6D)
	local character = Outfits.model(outfit, side):Clone() :: any
	for _, d in character:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = d.Name == "HumanoidRootPart", false, false, false
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	character:PivotTo(at * character.HumanoidRootPart.CFrame:ToObjectSpace(character:GetPivot()))

	-- The gun goes in the hand the way RevolverService does it.
	local guns = (ReplicatedStorage :: any).Assets.Revolvers
	local template = if type(skin) == "string" then guns:FindFirstChild(skin) else nil
	local gun = (template or guns.Base):Clone()
	gun.Name = "Revolver"
	for _, d in gun:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = false, false, false, false end
	end
	if who then Charm.hang(gun, who, if template then template.Name else "Base") end
	local hand = character.RightHand
	local motor = Instance.new("Motor6D")
	motor.Part0, motor.Part1 = hand, gun.Frame
	motor.C0, motor.C1 = hand.RightGripAttachment.CFrame, gun.Frame.Grip.CFrame
	gun:PivotTo(hand.CFrame * motor.C0 * motor.C1:Inverse() * gun.Frame.CFrame:ToObjectSpace(gun:GetPivot()))
	gun.Parent = character
	motor.Parent = hand
	return character, motor
end
