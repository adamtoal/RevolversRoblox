--!strict
-- Turns every gunshot down for a moment, so the kill and death sounds are heard clearly. QuietShots(seconds)

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local QUIET = 0.5 -- of the normal loudness; still loud enough to hear someone shooting at you
local DOWN, UP = 0.06, 0.4 -- seconds to turn down, and to come back

local quietUntil = 0

return function(seconds: number)
	local group = SoundService:FindFirstChild("Shots", true)
	if not group then return end
	quietUntil = math.max(quietUntil, os.clock() + seconds)
	TweenService:Create(group, TweenInfo.new(DOWN), { Volume = QUIET }):Play()
	task.delay(quietUntil - os.clock(), function()
		-- A later sound may have asked for longer.
		if os.clock() >= quietUntil then TweenService:Create(group, TweenInfo.new(UP), { Volume = 1 }):Play() end
	end)
end
