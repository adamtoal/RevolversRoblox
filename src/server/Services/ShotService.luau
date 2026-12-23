--!strict
-- Decides what every shot hit. Server only, outside the simulation.
-- The Combat simulation group bumps `ShotCount` and records `ShotDirection` on the shooter's root when a
-- shot is allowed (alive, cooldown passed). After each simulation step this service sees the new shot,
-- casts a ray from the shooter's gun muzzle along that direction, and eliminates a living enemy it hits.
-- The ray starts at the barrel (server's own copy of the gun), never the camera: what counts is where the gun is.
-- A gun clipping into a wall or corner hits that surface (Revolver.cast).
-- Then it tells every client, for shot effects and kill feedback.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared:WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Revolver = require(Shared:WaitForChild("Revolver") :: ModuleScript)
local Validate = require(Shared:WaitForChild("Validate") :: ModuleScript)
local RoundService = require(script.Parent:WaitForChild("RoundService") :: ModuleScript)

local ShotService = {}

-- Last ShotCount handled, per character root (a new character starts again at 0).
local handled: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function isEnemy(a: Player, b: Player): boolean
	-- No team yet = no kills (players are always on a team in matches).
	return a.Team ~= nil and b.Team ~= nil and a.Team ~= b.Team
end

local function resolveShot(shooter: Player, character: Model, root: BasePart)
	local direction = root:GetAttribute("ShotDirection")
	if not Validate.direction(direction) then return end

	-- Ignore the shooter, and every HumanoidRootPart: it's an invisible box bigger than the body.
	local exclude: { Instance } = { character }
	for _, player in Players:GetPlayers() do
		local other = player.Character
		local otherRoot = other and other:FindFirstChild("HumanoidRootPart")
		if otherRoot then
			table.insert(exclude, otherRoot)
		end
	end
	rayParams.FilterDescendantsInstances = exclude

	local hitPosition, result = Revolver.cast(character, direction :: Vector3, Combat.MaxRange, rayParams)
	if hitPosition == nil then return end

	local victim: Player? = nil
	if result then
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local target = model and Players:GetPlayerFromCharacter(model)
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		-- Any hit on a living enemy eliminates them, wherever it lands (no headshot bonus),
		-- unless they have spawn protection (a ForceField from SpawnService). The shot still stops there.
		local protected = model ~= nil and model:FindFirstChildOfClass("ForceField") ~= nil
		if target and humanoid and humanoid.Health > 0 and isEnemy(shooter, target) and not protected then
			humanoid.Health = 0
			victim = target
		end
	end

	Remotes.get("ShotFired"):FireAllClients(shooter, hitPosition, result and result.Normal, result and result.Instance)
	if victim then
		RoundService.addKill(shooter)
		Remotes.get("Eliminated"):FireAllClients(shooter, victim)
	end
end

function ShotService.start()
	RunService.PostSimulation:Connect(function()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if character == nil or root == nil then continue end
			local count = root:GetAttribute("ShotCount") or 0
			if count > (handled[root] or 0) then
				handled[root] = count
				resolveShot(player, character, root)
			end
		end
	end)
end

return ShotService
