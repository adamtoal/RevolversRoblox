--!strict
-- Outlines round the living, only on your own screen, whichever team you are on:
--   teammates blue, also through walls; enemies (everyone in Free for All) thin red, only the parts you can see,
--   and not while they have a killstreak aura: that keeps its own look (user, 2026-12-28).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Auras = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Auras") :: ModuleScript) :: any
local AuraController = require(script.Parent:WaitForChild("AuraController") :: ModuleScript) :: any
local GhostController = require(script.Parent:WaitForChild("GhostController") :: ModuleScript) :: any

type Look = { Color: Color3, Show: number, Depth: Enum.HighlightDepthMode } -- Show: how solid the line is
local MATE: Look = { Color = Color3.fromRGB(77, 176, 255), Show = 0.9, Depth = Enum.HighlightDepthMode.AlwaysOnTop }
local ENEMY: Look = { Color = Color3.fromRGB(255, 48, 42), Show = 1, Depth = Enum.HighlightDepthMode.Occluded } -- never through walls

local outlines: { [Model]: Highlight } = {} -- by the body; gone as soon as the body isn't a living fighter's

local TeamOutlineController = {}

-- The outline for this body: nil unless it is alive in a match that is going on.
local function lookOf(who: Participants.Participant, character: Model): Look?
	local own = Players.LocalPlayer
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if who == own or own.Team == nil or GhostController.has(character) or Participants.team(who) == nil or Round.state() == "Ended"
		or character.Parent == nil or character:GetAttribute("Armed") ~= true or humanoid == nil or humanoid.Health <= 0 then return nil end
	if not Participants.enemies(own, who) then return MATE end
	return if AuraController.level(who:GetAttribute("Streak") or 0) == 0 then ENEMY else nil
end

function TeamOutlineController.start()
	RunService:BindToRenderStep("TeamOutlines", Enum.RenderPriority.Last.Value, function()
		local alive: { [Model]: boolean } = {}
		for _, who in Participants.all() do
			local character = Participants.character(who)
			local look = character and lookOf(who, character)
			if character == nil or look == nil then continue end
			alive[character] = true
			local highlight = outlines[character]
			if highlight == nil then
				highlight = Instance.new("Highlight")
				highlight.Name, highlight.Adornee, highlight.FillTransparency = "TeamOutline", character, 1
				highlight.Parent = Workspace
				outlines[character] = highlight
			end
			highlight.DepthMode, highlight.OutlineColor, highlight.OutlineTransparency = look.Depth, look.Color, 1 - look.Show
			Auras.covered[character] = true -- one Highlight per body: a teammate's killstreak aura keeps only its glow and flames
		end
		for character, highlight in outlines do
			if alive[character] then continue end
			highlight:Destroy()
			outlines[character], Auras.covered[character] = nil, nil
		end
	end)
end

return TeamOutlineController
