--!strict
-- Hands out medals for special kills (Shared/Medals has the rules). ShotService reports every kill that scores.
-- Bots count, as killers and as victims, but there is no screen to tell.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Medals = require(Shared:WaitForChild("Medals") :: ModuleScript) :: any
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local ProgressService = require(script.Parent:WaitForChild("ProgressService") :: ModuleScript)

local MedalService = {}

local tracker = Medals.new()
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
ground.CollisionGroup = Participants.BODIES -- nobody stands on somebody

-- Really off the ground, not just stepping down a stair.
function MedalService.inAir(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil or humanoid.FloorMaterial ~= Enum.Material.Air then return false end
	ground.FilterDescendantsInstances = { character }
	return Workspace:Raycast(root.Position, -Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight + Config.AirHeight), ground) == nil
end

-- Rolling, or only just done. AbilityEndsAt is set by rolls only (Simulation/PlayerMovement), on the simulation's clock.
function MedalService.rolled(character: Model): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	local endsAt = root and root:GetAttribute("AbilityEndsAt")
	return type(endsAt) == "number" and endsAt > 0 and time() <= endsAt + Config.RollGrace
end

function MedalService.onKill(killer: Participants.Participant, victim: Participants.Participant, how: any)
	local earned = tracker:kill(killer, victim, how, os.clock())
	if #earned > 0 and not Participants.isBot(killer) then
		Remotes.get("Medals"):FireClient(killer, earned)
		ProgressService.medals(killer, earned)
	end
end

function MedalService.start()
	local round = ReplicatedStorage:WaitForChild(Round.FOLDER_NAME)
	round:GetAttributeChangedSignal("State"):Connect(function()
		if Round.state() == "Playing" then tracker = Medals.new() end
	end)
	Participants.onRemoved(function(who) tracker:forget(who) end)
end

return MedalService
