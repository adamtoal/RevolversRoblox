--!strict
-- Killstreak auras (look: Ui/Auras, levels: Config/Auras). Everyone sees them on everyone, bots too, while a match is being played.
-- Your own in first person is on the hand and gun instead, because the body is hidden there.
-- The server counts: attribute Streak on each participant (RoundService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Auras") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Auras = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Auras") :: ModuleScript) :: any
local Viewmodel = require(script.Parent:WaitForChild("Viewmodel") :: ModuleScript)

local AuraController = {}

type Worn = { aura: any, level: number }

local worn: { [Model]: Worn } = {} -- by the body, or the first-person hand; an entry goes when its aura has faded
local reached: { [Participants.Participant]: number } = {} -- the level each one had last frame, to see a new one being reached

function AuraController.level(streak: number): number
	local level = 0
	for i, look in Config.Levels do
		if streak >= look.Kills then level = i end
	end
	return level
end

local function levelOf(who: Participants.Participant, character: Model?): number
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 or Round.state() ~= "Playing" then return 0 end
	return AuraController.level((who:GetAttribute("Streak") or 0) :: number)
end

local function wear(body: Model, level: number, fresh: boolean, hand: boolean)
	local old = worn[body]
	if old and old.level == level then return end
	if level == 0 then
		if old then
			old.level = 0
			old.aura:stop()
		end
		return
	end
	-- Half streamed in: wait, or parts would stay without
	if not hand and not (body.Parent and body:FindFirstChild("HumanoidRootPart") and body:FindFirstChild("Head") and body:FindFirstChild("RightHand") and body:FindFirstChild("LeftFoot")) then return end
	if old then old.aura:destroy() end
	local aura = Auras.new(body, level, hand)
	worn[body] = { aura = aura, level = level }
	if fresh then aura:pop() end
end

function AuraController.start()
	Participants.onRemoved(function(who) reached[who] = nil end)

	RunService:BindToRenderStep("Auras", Enum.RenderPriority.Last.Value, function(dt)
		local camera = Workspace.CurrentCamera
		if camera == nil then return end
		for _, who in Participants.all() do
			local character = Participants.character(who)
			local level = levelOf(who, character)
			local fresh = level > (reached[who] or 0)
			reached[who] = level
			if character then wear(character, level, fresh, false) end
			local hand = if who == Players.LocalPlayer then Viewmodel.shown() else nil
			if hand then wear(hand, level, fresh, true) end
		end
		for body, w in worn do
			if not w.aura:update(math.min(dt, 0.1), camera) then worn[body] = nil end
		end
	end)
end

return AuraController
