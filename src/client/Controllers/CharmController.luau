--!strict
-- Swings the charms that hang from guns (Shared/Charm): everyone's in a match, and the one in the Loadout and on the winner screen.
-- The one in your own hand in first person belongs to Viewmodel. Only on this screen.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Charms = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Charms") :: ModuleScript)
local charmSwing = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("CharmSwing") :: ModuleScript)

local CharmController = {}

local swings: { [Instance]: charmSwing.Swing } = {} -- cleared when a charm goes

function CharmController.start()
	CollectionService:GetInstanceRemovedSignal("Charm"):Connect(function(charm) swings[charm] = nil end)
	RunService:BindToRenderStep("Charms", Enum.RenderPriority.Camera.Value + 7, function(dt)
		local eye = Workspace.CurrentCamera.CFrame.Position
		for _, charm: any in CollectionService:GetTagged("Charm") do
			local hang, plate = charm:FindFirstChild("Hang"), charm:FindFirstChild("Plate")
			local shown = charm.LocalTransparencyModifier < 0.9
			if plate and plate:FindFirstChild("Gui") then plate.Gui.Enabled = shown end -- a SurfaceGui doesn't hide with its part
			if not shown or hang == nil or hang.Part0 == nil or not charm:IsDescendantOf(Workspace) or (charm.Position - eye).Magnitude > Charms.Far then
				swings[charm] = nil
				continue
			end
			local swing = swings[charm] or charmSwing(Charms.Yaw, charm:GetAttribute("Up"))
			swings[charm] = swing
			hang.C0 = swing(hang.Part0.CFrame, dt)
		end
	end)
end

return CharmController
