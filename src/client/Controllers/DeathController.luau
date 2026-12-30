--!strict
-- Death animations in matches. When the server announces an elimination, every client plays the death
-- on the victim with adamtoal's `Assets.Effects.DeathEffects.play(victimCharacter, killerPosition, deathName)`
-- (docs/ASSETS.md). Visual only: it decides nothing.
--   deathName: the killer's equipped death, sent by the server as Eliminated's third argument; nil plays
--     the default (Dramatic). The server always sends one (LoadoutService).
--   DeathEffects animates a copy and hides the real body while the copy plays, so a respawn never cuts it
--     short. The real body stays in the world until the server replaces the character (Match.RespawnDelay,
--     plus streaming), which can be after the copy has gone: this keeps it hidden until it's removed, so
--     the body never shows twice. Each character plays its death once.
--   The copy glows red, so nobody mistakes someone who is falling over for someone still fighting. Never through walls.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript)

local bodyParts = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("BodyParts") :: ModuleScript) :: any

local RED = Color3.fromRGB(255, 45, 40)
local FLASH, GLOW = 0.35, 0.78 -- how see-through the red over the body is: at the hit, and after it
local SETTLE = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local DeathController = {}

-- Dead bodies to keep hidden until they leave the world. Plain table (Roblox can drop weak Instance keys
-- early); an entry is removed once its body is gone.
local deadBodies: { [Model]: true } = {}

local function hide(character: Model)
	local body = bodyParts(character)
	for _, part in body.parts do part.LocalTransparencyModifier = 1 end
	for _, decal in body.decals do decal.LocalTransparencyModifier = 1 end
end

local function glow(body: Model)
	local red = Instance.new("Highlight")
	red.Name = "Dead"
	red.OutlineColor, red.FillColor = RED, RED
	red.OutlineTransparency, red.FillTransparency = 0, FLASH
	red.DepthMode = Enum.HighlightDepthMode.Occluded
	red.Adornee = body
	red.Parent = body
	TweenService:Create(red, SETTLE, { FillTransparency = GLOW }):Play()
	local torso = body:FindFirstChild("UpperTorso")
	if torso == nil then return end
	local light = Instance.new("PointLight") -- a highlight's edge is only a thin line; this is the glow around it
	light.Color, light.Range, light.Brightness, light.Shadows = RED, 10, 6, false
	light.Parent = torso
	TweenService:Create(light, SETTLE, { Brightness = 2.5 }):Play()
end

function DeathController.start()
	local effects = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Effects")
	local DeathEffects = require(effects:WaitForChild("DeathEffects") :: ModuleScript) :: any

	Remotes.get("Eliminated").OnClientEvent:Connect(function(killer: unknown, victim: unknown, deathName: unknown)
		if typeof(victim) ~= "Instance" then return end
		local character = Participants.character(victim)
		-- Not drawn on this screen (streamed out, or already replaced): nothing to animate.
		if character == nil or character.Parent == nil or deadBodies[character] then return end
		deadBodies[character] = true

		local killerPosition: Vector3? = nil
		if typeof(killer) == "Instance" then
			local killerCharacter = Participants.character(killer)
			local killerRoot = killerCharacter and killerCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
			killerPosition = killerRoot and killerRoot.Position
		end
		local name = if type(deathName) == "string" then deathName else nil
		local ok, problem = pcall(DeathEffects.play, character, killerPosition, name)
		if ok and typeof(problem) == "Instance" and problem:IsA("Model") then
			if not problem:GetAttribute("NoGlow") then glow(problem) end -- a death can do without (RedCloud)
		elseif not ok then
			warn(`[DeathController] Death animation failed for {victim.Name}: {problem}`)
		end
	end)

	RunService.PreRender:Connect(function()
		for character in deadBodies do
			if character.Parent == nil then
				deadBodies[character] = nil
			else
				hide(character)
			end
		end
	end)
end

return DeathController
