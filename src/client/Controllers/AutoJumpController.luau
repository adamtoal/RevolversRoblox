--!strict
-- Running squarely into something low jumps onto or over it by itself (numbers: Config/Movement.AutoJump).
-- It presses the player's own jump button, so the simulation, the server and the sounds treat it as any other jump.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Movement = require(Shared:WaitForChild("Config"):WaitForChild("Movement") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)

local PlayerSettings = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("PlayerSettings") :: ModuleScript) :: any

local AutoJumpController = {}

local BODY = Vector3.new(1.4, 4, 0.4)

local player = Players.LocalPlayer
local hop = Movement.AutoJump
local binding: any = nil
local pressedAt = -math.huge
local held = false

-- What a body bumps into: walls and things, no characters and nothing you can walk through.
local solid = RaycastParams.new()
solid.CollisionGroup = Participants.BODIES
solid.RespectCanCollide = true

-- Something low right ahead, with room for you above it and ground behind its front.
local function canHop(humanoid: Humanoid, root: BasePart, direction: Vector3): boolean
	local feet = root.Position - Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2)
	local facing = CFrame.lookAlong(feet, direction)
	local low = Vector3.new(BODY.X, hop.Rise - hop.Step, BODY.Z)
	local hit = Workspace:Blockcast(facing + Vector3.yAxis * (hop.Step + low.Y / 2), low, direction * hop.Reach, solid)
	if hit == nil or -hit.Normal:Dot(direction) < hop.Straight then return false end
	if hit.Instance:IsA("TrussPart") then return false end -- a ladder
	if Workspace:Blockcast(facing + Vector3.yAxis * (hop.Rise + BODY.Y / 2), BODY, direction * (hop.Reach + 1), solid) then return false end
	if Workspace:Raycast(feet + Vector3.yAxis * hop.Step, Vector3.yAxis * (hop.Rise + BODY.Y - hop.Step), solid) then return false end -- a low ceiling
	for _, beyond in hop.Beyond do
		local past = feet + direction * (hit.Distance + beyond) + Vector3.yAxis * hop.Rise
		if Workspace:Raycast(past, -Vector3.yAxis * (hop.Rise + hop.Drop), solid) == nil then return false end
	end
	return true
end

local function update()
	if held then
		if os.clock() - pressedAt < hop.Press then return end
		held = false
		binding:Fire(false)
	end
	if not PlayerSettings.get("AutoJump") then return end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil or humanoid.Health <= 0 or Round.waiting() then return end
	if humanoid.FloorMaterial == Enum.Material.Air or humanoid:GetState() ~= Enum.HumanoidStateType.Running then return end
	if time() < ((root:GetAttribute("AbilityEndsAt") or 0) :: number) then return end -- rolling
	local move = humanoid.MoveDirection * Vector3.new(1, 0, 1)
	if move.Magnitude < 0.1 or not canHop(humanoid, root, move.Unit) then return end
	pressedAt, held = os.clock(), true
	binding:Fire(true)
end

function AutoJumpController.start()
	player.AutoJumpEnabled = false -- Roblox's own, on phones only: it doesn't look where you land
	task.spawn(function()
		local action = player:FindFirstChild("JumpAction", true)
		while action == nil do -- Roblox makes it
			task.wait(0.5)
			action = player:FindFirstChild("JumpAction", true)
		end
		binding = Instance.new("InputBinding")
		binding.Name, binding.Type, binding.Parent = "AutoJump", Enum.InputBindingType.Scriptable, action
		RunService.PreSimulation:Connect(update)
	end)
end

return AutoJumpController
