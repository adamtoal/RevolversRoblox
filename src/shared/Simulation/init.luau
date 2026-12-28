--!strict
-- The one entry point for all Server Authority gameplay (Roblox's Simulation template).
-- Started by the Client and Server scripts under it. Mechanics go in the group modules in GROUPS.
--
-- Inside the simulation (anything SimulatePlayer/Simulate calls): no os.time/tick, no math.random,
-- no task.wait/WaitForChild, no Health writes, no Destroy, no Sound:Play, no RemoteEvents.
-- Changing state lives in attributes on the HumanoidRootPart. Read input only from InputActions.

local RunService = game:GetService("RunService")

local Participants = require(script.Parent:WaitForChild("Participants") :: ModuleScript)

local CONTEXT_NAME = "GameplayContext"

-- Every group module, in the order they run each step.
local GROUPS: { any } = {
	require(script:WaitForChild("PlayerMovement") :: ModuleScript),
	require(script:WaitForChild("Combat") :: ModuleScript),
}

local module = {}

-- One shared InputContext per player, holding every group's actions. Server only, outside the simulation.
-- A bot has the same one, with script-driven bindings instead of keys (server scripts Fire them) and its own JumpAction.
local function ensureInputContext(player: Participants.Participant)
	local bot = Participants.isBot(player)
	local context = player:FindFirstChild(CONTEXT_NAME)
	local isNew = context == nil
	if context == nil then
		context = Instance.new("InputContext")
		context.Name = CONTEXT_NAME
	end
	assert(context ~= nil)
	for _, group in GROUPS do
		for _, spec in group.Actions or {} do
			if context:FindFirstChild(spec.Name) == nil then
				local action = Instance.new("InputAction")
				action.Name = spec.Name
				action.Type = spec.Type
				for _, key in if bot then {} else spec.Keys or {} do
					local binding = Instance.new("InputBinding")
					binding.Name, binding.KeyCode = key.Name, key -- SettingsService finds the roll key by this name
					binding.Parent = action
				end
				-- Computed input (e.g. aim direction): one binding a client script drives with binding:Fire(value).
				if spec.Scriptable or bot then
					local binding = Instance.new("InputBinding")
					binding.Name = "Scriptable"
					binding.Type = Enum.InputBindingType.Scriptable
					binding.Parent = action
				end
				action.Parent = context
			end
		end
	end
	if bot and context:FindFirstChild("JumpAction") == nil then
		local jump = Instance.new("InputAction")
		jump.Name, jump.Type = "JumpAction", Enum.InputActionType.Bool
		local binding = Instance.new("InputBinding")
		binding.Name, binding.Type, binding.Parent = "Scriptable", Enum.InputBindingType.Scriptable, jump
		jump.Parent = context
	end
	if isNew then
		context.Parent = player
	end
end

local function checkActionNames()
	local seen = {}
	for _, group in GROUPS do
		for _, spec in group.Actions or {} do
			assert(not seen[spec.Name], "Two groups declare the action " .. spec.Name .. ": names must be unique")
			assert(spec.Name ~= "JumpAction", "JumpAction is a built-in action name: pick another")
			seen[spec.Name] = true
		end
	end
end

-- Runs on client and server, and again on every resimulation.
function module.Simulate(deltaTime: number)
	for _, player in Participants.all() do
		local character = Participants.character(player)
		if character == nil then continue end
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil then continue end -- not ready yet: skip, never wait
		-- On the client, skip characters that are not predicted (usually other players).
		if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None then continue end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local context = player:FindFirstChild(CONTEXT_NAME)
		if humanoid == nil or context == nil then continue end
		for _, group in GROUPS do
			if group.SimulatePlayer then
				group.SimulatePlayer(player, humanoid, root, context, deltaTime)
			end
		end
	end
	for _, group in GROUPS do
		if group.Simulate then
			group.Simulate(deltaTime)
		end
	end
end

-- Runs once on each side. Not part of the simulation, so it has no restrictions.
function module.Start()
	checkActionNames()
	for _, group in GROUPS do
		if group.Start then
			group.Start()
		end
	end
	if RunService:IsServer() then
		Participants.onAdded(ensureInputContext)
	end
	RunService:BindToSimulation(module.Simulate)
end

return module
