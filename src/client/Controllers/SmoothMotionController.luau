--!strict
-- Bots glide instead of stepping: their real position only changes about 60 times a second or less, and Roblox
-- doesn't fill in the frames between for characters this client doesn't predict. Only on this screen; the next update from the
-- server replaces it. Everything that reads a root afterwards this frame (camera, names, effects) gets the drawn position, also
-- ShotReportController, so the server judges a shot by exactly what was on screen.
-- Never real players: one write to a player's root and the server's updates for them stop showing, so they stand still and then
-- jump (measured with two clients, 2026-12-29: still in up to 99% of the frames; left alone 6%). Shifting the body on its root
-- instead is no use: Roblox only applies that 60 times a second.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local inView = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("InView") :: ModuleScript)
local newSmoother = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("StepSmoother") :: ModuleScript) :: any

local JUMP = 8 -- studs in one step: a teleport
local MARGIN = 12 -- studs around the screen in which someone still counts as on it (Shared/InView): moving a whole body costs time

local SmoothMotionController = {}

local smoothers: { [BasePart]: (CFrame, number) -> CFrame } = {}

function SmoothMotionController.start()
	RunService:BindToRenderStep("SmoothMotion", Enum.RenderPriority.Camera.Value - 1, function(dt)
		local camera = Workspace.CurrentCamera
		if camera == nil then return end
		local roots: { BasePart }, frames: { CFrame } = {}, {}
		for _, who in Participants.bots() do
			local character = Participants.character(who)
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root == nil or not root:IsDescendantOf(Workspace) then continue end
			local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
			-- Predicted: Roblox moves it every frame already. Climbing: one write and the server's updates no longer show until it gets
			-- off, so it would freeze at the foot of the ladder and pop up at the top.
			if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.Predicted or humanoid and humanoid:GetState() == Enum.HumanoidStateType.Climbing then
				smoothers[root] = nil
				continue
			end
			local smooth = smoothers[root]
			if smooth == nil then
				smooth = newSmoother(JUMP)
				smoothers[root] = smooth
			end
			local now = root.CFrame
			local drawn = smooth(now, dt)
			if drawn ~= now and inView(camera, now.Position, MARGIN) then
				table.insert(roots, root)
				table.insert(frames, drawn)
			end
		end
		if #roots > 0 then Workspace:BulkMoveTo(roots, frames, Enum.BulkMoveMode.FireCFrameChanged) end
		for root in smoothers do
			if root.Parent == nil then smoothers[root] = nil end
		end
	end)
end

return SmoothMotionController
