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

local JUMP = 8 -- studs in one step: a teleport
local GLIDE = 0.05 -- seconds it takes to follow: longer is smoother but later. Replayed on what really came in (2026-12-31): uneven 0.68 as it comes, 0.13 with this
local MARGIN = 12 -- studs around the screen in which someone still counts as on it (Shared/InView): moving a whole body costs time

local SmoothMotionController = {}

type Glider = { drawn: CFrame, target: CFrame, speed: Vector3 }
local gliders: { [BasePart]: Glider } = {}

-- A critically damped spring to the newest position: its speed never jumps, so updates that come in unevenly don't show, and it never overshoots.
local function glide(g: Glider, now: CFrame, dt: number): CFrame
	if (now.Position - g.drawn.Position).Magnitude > JUMP then
		g.drawn, g.target, g.speed = now, now, Vector3.zero
		return now
	end
	if not now:FuzzyEq(g.drawn, 1e-4) then g.target = now end -- the same: only what was written here last frame, nothing new came in
	local rate = 2 / GLIDE
	local keep = math.exp(-rate * dt)
	local behind = g.drawn.Position - g.target.Position
	local push = (g.speed + behind * rate) * dt
	g.speed = (g.speed - push * rate) * keep
	g.drawn = g.drawn.Rotation:Lerp(g.target.Rotation, 1 - keep) + g.target.Position + (behind + push) * keep
	if (g.drawn.Position - g.target.Position).Magnitude < 1e-3 and g.speed.Magnitude < 0.01 and g.drawn.LookVector:Dot(g.target.LookVector) > 0.99999 then g.drawn = g.target end -- stands still: nothing to write
	return g.drawn
end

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
				gliders[root] = nil
				continue
			end
			local now = root.CFrame
			local glider = gliders[root]
			if glider == nil then
				glider = { drawn = now, target = now, speed = Vector3.zero }
				gliders[root] = glider
			end
			local drawn = glide(glider, now, dt)
			if drawn ~= now and inView(camera, now.Position, MARGIN) then
				table.insert(roots, root)
				table.insert(frames, drawn)
			end
		end
		if #roots > 0 then Workspace:BulkMoveTo(roots, frames, Enum.BulkMoveMode.FireCFrameChanged) end
		for root in gliders do
			if root.Parent == nil then gliders[root] = nil end
		end
	end)
end

return SmoothMotionController
