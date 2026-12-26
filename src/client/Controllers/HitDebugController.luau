--!strict
-- Developer-only hit registration diagnostics, client side (Config/HitDebug). Changes no outcome.
--   Shot report: when your own shot fires (ShotCount rises on your root), sends the server what this
--   screen showed at that moment: muzzle, aim, every other character's hitboxes as drawn here, and
--   what the shot would hit against those boxes. HitDebugService joins it with the server's result.
--   Delay probe: every frame, records where each moving character is drawn, with the synced server
--   clock, and sends a batch every ProbeInterval. The server works out how far in the past that is.
--   Test aim (Studio only, Workspace attribute HitDebugTestAim = true): aims at the dummy's torso,
--   so automated measurements don't depend on human aim. Not aim assist: never runs in a live game.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared:WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript)
local HitDebug = require(Shared:WaitForChild("Config"):WaitForChild("HitDebug") :: ModuleScript)
local HitBoxes = require(Shared:WaitForChild("HitBoxes") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Revolver = require(Shared:WaitForChild("Revolver") :: ModuleScript)
local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript)

local DUMMY_TAG = "HitDebugDummy" -- same tag as Server/Services/HitHistory

local player = Players.LocalPlayer

local HitDebugController = {}

-- Allowed without asking the server: Studio, or listed in Config. (The server may allow more; see begin.)
local function active(): boolean
	return HitDebug.Enabled and (RunService:IsStudio() or table.find(HitDebug.AllowedUserIds, player.UserId) ~= nil)
end

-- Every other character that can be shot, as drawn on this screen.
local function targets(): { Model }
	local list = {}
	for _, other in Participants.all() do
		local character = Participants.character(other)
		if other ~= player and character and character.Parent then
			table.insert(list, character)
		end
	end
	for _, dummy in CollectionService:GetTagged(DUMMY_TAG) do
		if dummy:IsA("Model") and dummy.Parent then
			table.insert(list, dummy)
		end
	end
	return list
end

local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude

local function reportShot(character: Model, root: BasePart, count: number)
	local direction = root:GetAttribute("ShotDirection")
	local muzzle = Revolver.muzzle(character)
	if typeof(direction) ~= "Vector3" or muzzle == nil then return end
	local origin = muzzle.WorldPosition
	local now = Workspace:GetServerTimeNow()

	-- Against the boxes as drawn here: what you aimed at.
	local seen = {}
	local bestDistance, bestPart, bestTarget = math.huge, nil, nil
	local exclude: { Instance } = { character, Workspace.CurrentCamera }
	for _, target in targets() do
		local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if targetRoot == nil then continue end
		table.insert(exclude, target)
		local boxes = HitBoxes.capture(target)
		table.insert(seen, { target = target, root = targetRoot.Position, boxes = boxes })
		local distance, box = HitBoxes.raycast(origin, direction, Combat.MaxRange, boxes)
		if distance and box and distance < bestDistance then
			bestDistance, bestPart, bestTarget = distance, box.name, target
		end
	end
	local folder = Workspace:FindFirstChild("HitDebug")
	if folder then
		table.insert(exclude, folder)
	end
	-- A wall in front of the box wins.
	worldParams.FilterDescendantsInstances = exclude
	local wall = Workspace:Raycast(origin, direction * math.min(bestDistance, Combat.MaxRange), worldParams)
	local predictedPosition: Vector3? = nil
	if wall then
		bestPart, bestTarget = nil, nil
		predictedPosition = wall.Position
	elseif bestTarget then
		predictedPosition = origin + direction * bestDistance
	end

	Remotes.get("HitDebugReport"):FireServer("shot", {
		spawnIndex = character:GetAttribute("SpawnIndex") or 0,
		shotCount = count,
		time = now,
		origin = origin,
		direction = direction,
		predictedPosition = predictedPosition,
		predictedPart = bestPart,
		predictedTarget = bestTarget,
		seen = seen,
	})
end

-- Shot watching ------------------------------------------------------------------------------------

local shownRoot: BasePart? = nil
local shownCount = 0

local function watchShots()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character == nil or root == nil then return end
	local count = root:GetAttribute("ShotCount") or 0
	if root ~= shownRoot then
		shownRoot, shownCount = root, count
		return
	end
	if count > shownCount then
		shownCount = count
		reportShot(character, root, count)
	end
end

-- Delay probe --------------------------------------------------------------------------------------

local samples: { { target: Model, t: number, root: Vector3 } } = {}
local lastPositions: { [Model]: Vector3 } = {} -- reset every batch
local lastSent = os.clock()
local frames = 0

local function probe(deltaTime: number)
	frames += 1
	local now = Workspace:GetServerTimeNow()
	for _, target in targets() do
		local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil then continue end
		local position = root.Position
		local last = lastPositions[target]
		lastPositions[target] = position
		if last and deltaTime > 0 and (position - last).Magnitude / deltaTime >= HitDebug.ProbeMinSpeed then
			table.insert(samples, { target = target, t = now, root = position })
			if #samples > HitDebug.ProbeMaxSamples then
				table.remove(samples, 1)
			end
		end
	end
	local elapsed = os.clock() - lastSent
	if elapsed >= HitDebug.ProbeInterval then
		if #samples > 0 then
			Remotes.get("HitDebugReport"):FireServer("probe", { samples = samples, fps = frames / elapsed })
		end
		samples = {}
		table.clear(lastPositions)
		frames = 0
		lastSent = os.clock()
	end
end

-- Test aim (Studio only) ---------------------------------------------------------------------------

local function testAimPoint(): Vector3?
	if Workspace:GetAttribute("HitDebugTestAim") ~= true then return nil end
	for _, dummy in CollectionService:GetTagged(DUMMY_TAG) do
		local torso = dummy:FindFirstChild("UpperTorso") :: BasePart?
		if torso then
			return torso.Position
		end
	end
	return nil
end

local started = false

-- Starts recording and reporting. Only the server knows who's allowed on a Roblox server (the
-- tester list lives in ServerStorage), so outside Studio this waits for the server's greeting.
local function begin()
	if started then return end
	started = true
	if RunService:IsStudio() then
		CameraController.aimOverride = testAimPoint
	end
	-- After the camera, viewmodel and shot effects have run this frame.
	RunService:BindToRenderStep("HitDebug", Enum.RenderPriority.Camera.Value + 5, function(deltaTime)
		watchShots()
		probe(deltaTime)
	end)
end

function HitDebugController.start()
	if not HitDebug.Enabled then return end
	-- The server's diagnostics lines, printed here so they show in your own Output (Team Test, live
	-- servers). The server only sends them to allowed testers, so the first one switches this client on.
	Remotes.get("HitDebugLog").OnClientEvent:Connect(function(line: any)
		if type(line) == "string" then
			print(line)
			begin()
		end
	end)
	if active() then
		begin()
	end
end

return HitDebugController
