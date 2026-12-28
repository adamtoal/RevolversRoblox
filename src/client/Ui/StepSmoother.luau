--!strict
-- The simulation moves things 60 times a second (what comes over the network can be slower), but a screen draws more often than
-- that. This fills in the frames between: give it the newest value every frame, and it returns one that glides from step to step.
-- It runs one step behind, about 1/60 s. A jump farther than `jump` studs (a respawn) isn't glided,
-- and nothing is on a slow device that gets a new step nearly every frame: there is nothing to fill in, it would only be late.

local FASTEST, SLOWEST = 1 / 70, 0.1 -- seconds between steps
local SLOW_FRAME = 1 / 45 -- seconds
local LEARN = 0.1 -- how fast it follows a changing rate

local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3 and a.LookVector:Dot(b.LookVector) > 0.999999 and a.UpVector:Dot(b.UpVector) > 0.999999
end

return function(jump: number): (value: CFrame, dt: number) -> CFrame
	local from: CFrame?, to: CFrame, drawn: CFrame = nil, CFrame.identity, CFrame.identity
	local every = 1 / 60 -- the usual time between two steps
	local since, lead = 0, 0 -- time gliding to the newest step, of which `lead` was before it came in

	return function(value: CFrame, dt: number): CFrame
		since += dt
		if from == nil or (value.Position - drawn.Position).Magnitude > jump then
			from, to, drawn, since, lead = value, value, value, 0, 0
		elseif not same(value, to) and not same(value, drawn) then -- `drawn`: the caller wrote it back, nothing new came in
			local gap = since - lead
			if gap < SLOWEST then every += (math.max(gap, FASTEST) - every) * LEARN end
			from, to, since, lead = drawn, value, dt, dt -- this frame moves on at the same pace
		end
		drawn = if dt > SLOW_FRAME and every < dt * 1.5 then value else (from :: CFrame):Lerp(to, math.min(since / (every + lead), 1))
		return drawn
	end
end
