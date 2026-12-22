--!strict
-- Simulation group: revolver combat. 1A: Hold pose while the revolver is in hand. 1C adds firing.
-- Runs inside the simulation: see the rules at the top of Simulation/init.luau.

local Animations = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript)

local group = {}

group.Actions = {}

local holdAnimation = Instance.new("Animation")
holdAnimation.AnimationId = Animations.Hold

function group.SimulatePlayer(_player: Player, humanoid: Humanoid, root: BasePart, _context: Instance, _deltaTime: number)
	if Animations.Hold == "" then return end
	local character = root.Parent
	-- RevolverService attaches the revolver on spawn; wait for it instead of holding nothing.
	if character == nil or character:FindFirstChild("Revolver") == nil then return end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then return end

	-- Never keep a track between steps: a rollback can replace it. Look it up each step.
	local track = animator:GetTrackByAnimationId(holdAnimation.AnimationId) or animator:LoadAnimation(holdAnimation)
	if not track.IsPlaying then
		track:Play()
	end
end

return group
