--!strict
-- Plays Adam's shot effects (muzzle flash, tracer, impact) once per shot, outside the simulation.
--   Your own shots: played the moment your prediction fires (ShotCount goes up on your root), from the
--   viewmodel's muzzle in first person, so firing feels instant. The server's copy is then ignored.
--   Everyone else's shots: played when the server's ShotFired arrives.
-- Visual only: what a shot hit is decided by ShotService on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared:WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Revolver = require(Shared:WaitForChild("Revolver") :: ModuleScript)
local ShotEffects = require(ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Effects"):WaitForChild("ShotEffects") :: ModuleScript)

local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript)
local CrosshairController = require(script.Parent:WaitForChild("CrosshairController") :: ModuleScript)
local Viewmodel = require(script.Parent:WaitForChild("Viewmodel") :: ModuleScript)

local player = Players.LocalPlayer

local ShotEffectsController = {}

-- Highest ShotCount already shown for the current character. Only ever rises, so a rollback and replay
-- of the same shot never plays the effect twice.
local shownRoot: BasePart? = nil
local shownCount = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Same ray as the server (from the gun muzzle, ignoring the shooter and every HumanoidRootPart), for visuals only.
local function castFromMuzzle(character: Model, origin: Vector3, direction: Vector3): RaycastResult?
	local exclude: { Instance } = { character, Workspace.CurrentCamera }
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(exclude, root)
		end
	end
	rayParams.FilterDescendantsInstances = exclude
	return Workspace:Raycast(origin, direction * Combat.MaxRange, rayParams)
end

local function playOwnShot(character: Model, root: BasePart)
	local direction = root:GetAttribute("ShotDirection")
	local gunMuzzle = Revolver.muzzle(character)
	if typeof(direction) ~= "Vector3" or gunMuzzle == nil then return end
	local origin = gunMuzzle.WorldPosition
	local result = castFromMuzzle(character, origin, direction)
	local hitPosition = if result then result.Position else origin + direction * Combat.MaxRange

	Viewmodel.fired()
	CrosshairController.kick()
	-- First person: the tracer starts at the viewmodel's muzzle, since the real gun is hidden.
	local muzzle: (Attachment | CFrame)? = if CameraController.isFirstPerson() then Viewmodel.muzzleCFrame() else nil
	muzzle = muzzle or gunMuzzle
	if muzzle then
		ShotEffects.play(muzzle, hitPosition, result and result.Normal, result and result.Instance :: BasePart?)
	end
end

local function watchOwnShots()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character == nil or root == nil then return end
	local count = root:GetAttribute("ShotCount") or 0
	if root ~= shownRoot then
		shownRoot, shownCount = root, count -- new character: nothing fired yet
		return
	end
	if count > shownCount then
		shownCount = count
		playOwnShot(character, root)
	end
end

local function onShotFired(shooter: Player, hitPosition: Vector3, hitNormal: Vector3?, hitPart: BasePart?)
	if shooter == player then return end -- already played from our own prediction
	-- The shooter may be streamed out or respawning; then there's no gun to start from.
	local muzzle = Revolver.muzzle(shooter.Character)
	if muzzle then
		ShotEffects.play(muzzle, hitPosition, hitNormal, hitPart)
	end
end

function ShotEffectsController.start()
	Remotes.get("ShotFired").OnClientEvent:Connect(onShotFired)
	-- After the camera and viewmodel have moved this frame, so effects start at the right muzzle.
	RunService:BindToRenderStep("RevolverShotEffects", Enum.RenderPriority.Camera.Value + 3, watchOwnShots)
end

return ShotEffectsController
