--!strict
-- Hands out medals for special kills (Shared/Medals has the rules). ShotService reports every kill that scores.
-- Bots count, as killers and as victims, but there is no screen to tell.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bounties = require(Shared:WaitForChild("Config"):WaitForChild("Bounty") :: ModuleScript)
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local Medals = require(Shared:WaitForChild("Medals") :: ModuleScript) :: any
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Standings = require(Shared:WaitForChild("Standings") :: ModuleScript)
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

local function give(who: Participants.Participant, earned: { string })
	if #earned == 0 or Participants.isBot(who) then return end
	Remotes.get("Medals"):FireClient(who, earned)
	ProgressService.medals(who, earned)
end

function MedalService.onKill(killer: Participants.Participant, victim: Participants.Participant, how: any)
	give(killer, tracker:kill(killer, victim, how, os.clock()))
end

-- The one medal without a kill: in the lead of a Bounty match for a while, in one life.
local function watchLeader()
	local leader: Participants.Participant?, deaths, since = nil, 0, 0
	while true do
		task.wait(1)
		local now = if Round.mode() == "Bounty" and Round.state() == "Playing" and not Round.waiting() then Standings.leader() else nil
		local died = if now then (now:GetAttribute("RoundDeaths") or 0) :: number else 0
		if now ~= leader or died ~= deaths then
			leader, deaths, since = now, died, os.clock()
		elseif leader and os.clock() - since >= Bounties.AtLarge then
			since = math.huge -- once
			give(leader, { "StillAtLarge" })
		end
	end
end

function MedalService.start()
	local round = ReplicatedStorage:WaitForChild(Round.FOLDER_NAME)
	round:GetAttributeChangedSignal("State"):Connect(function()
		if Round.state() == "Playing" then tracker = Medals.new() end
	end)
	Participants.onRemoved(function(who) tracker:forget(who) end)
	task.spawn(watchLeader)
end

return MedalService
