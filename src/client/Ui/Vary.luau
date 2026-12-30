--!strict
-- A slightly different pitch each time, so the kill sound, death thump and footsteps never sound copied. sound.PlaybackSpeed = normal * vary()

local RANGE = 0.08 -- either way; 0.04 was barely heard (Adam)

local random = Random.new()

return function(): number
	return 1 + random:NextNumber(-RANGE, RANGE)
end
