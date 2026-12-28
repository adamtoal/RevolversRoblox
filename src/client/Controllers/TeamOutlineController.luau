--!strict
-- Teammates have a blue outline, also through walls, whichever team you are on; only on your own screen.
-- Never enemies, and nobody in Free for All.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Auras = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Auras") :: ModuleScript) :: any

local BLUE = Color3.fromRGB(77, 176, 255)
local SHOW = 0.9 -- how solid the line is

local outlines: { [Model]: Highlight } = {} -- by the body; gone as soon as it isn't a living teammate's

local TeamOutlineController = {}

-- Is this the body of a living teammate, in a match that is going on?
local function teammate(who: Participants.Participant, character: Model): boolean
	local own = Players.LocalPlayer
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return who ~= own and own.Team ~= nil and Participants.team(who) ~= nil and not Participants.enemies(own, who)
		and character.Parent ~= nil and character:GetAttribute("Armed") == true
		and humanoid ~= nil and humanoid.Health > 0 and Round.state() ~= "Ended"
end

function TeamOutlineController.start()
	RunService:BindToRenderStep("TeamOutlines", Enum.RenderPriority.Last.Value, function()
		local mates: { [Model]: boolean } = {}
		for _, who in Participants.all() do
			local character = Participants.character(who)
			if character == nil or not teammate(who, character) then continue end
			mates[character] = true
			if outlines[character] then continue end
			local highlight = Instance.new("Highlight")
			highlight.Name, highlight.DepthMode, highlight.Adornee = "TeamOutline", Enum.HighlightDepthMode.AlwaysOnTop, character
			highlight.FillTransparency, highlight.OutlineColor, highlight.OutlineTransparency = 1, BLUE, 1 - SHOW
			highlight.Parent = Workspace
			outlines[character] = highlight
			Auras.covered[character] = true -- one Highlight per body: a killstreak aura keeps only its glow and flames
		end
		for character, highlight in outlines do
			if mates[character] then continue end
			highlight:Destroy()
			outlines[character], Auras.covered[character] = nil, nil
		end
	end)
end

return TeamOutlineController
