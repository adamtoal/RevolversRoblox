--!strict
-- Sends the server a ShotReport for each of your own shots, the frame your prediction fires it
-- (ShotCount rises on your root): when it fired (synced server clock), where it started (the gun, or your eyes in first person), and
-- where this screen drew every other character. ShotService uses it to check the shot against what
-- you actually saw (lag compensation). It never says what was hit: the server decides that.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript)
local SmoothMotionController = require(script.Parent:WaitForChild("SmoothMotionController") :: ModuleScript)

local DUMMY_TAG = "HitDebugDummy" -- Studio test dummies (Server/Services/HitHistory) count as targets

local player = Players.LocalPlayer

local ShotReportController = {}

local watchedRoot: BasePart? = nil
local reportedCount = 0

local function views(): { { target: Model, root: Vector3 } }
	local list = {}
	local function add(model: Model?)
		local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if model and root then
			table.insert(list, { target = model, root = SmoothMotionController.drawn(root).Position })
		end
	end
	for _, other in Participants.all() do
		if other ~= player then
			add(Participants.character(other))
		end
	end
	for _, dummy in CollectionService:GetTagged(DUMMY_TAG) do
		if dummy:IsA("Model") then
			add(dummy)
		end
	end
	return list
end

local function check()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character == nil or root == nil then return end
	local count = root:GetAttribute("ShotCount") or 0
	if root ~= watchedRoot then
		watchedRoot, reportedCount = root, count -- new character: nothing fired yet
		return
	end
	if count <= reportedCount then return end
	reportedCount = count -- only ever rises, so a rollback and replay never reports twice
	local origin = CameraController.shotOrigin(character)
	if origin == nil then return end
	Remotes.get("ShotReport"):FireServer({
		spawnIndex = character:GetAttribute("SpawnIndex") or 0,
		shotCount = count,
		fireTime = Workspace:GetServerTimeNow(),
		origin = origin,
		views = views(),
	})
end

function ShotReportController.start()
	-- Right after the camera has moved this frame (same moment the aim was taken), before effects.
	RunService:BindToRenderStep("RevolverShotReport", Enum.RenderPriority.Camera.Value + 2, check)
end

return ShotReportController
