--!strict
-- One charm on its chain: a small pendulum. Give it the gun's Frame every frame; it answers where the charm hangs, relative to that Frame.
-- It swings when the gun speeds up, stops or turns, not while it just moves along (Config/Charms).

local Charms = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Charms") :: ModuleScript)

export type Swing = (frame: CFrame, dt: number) -> CFrame

local STEP = 1 / 120 -- the pendulum moves in small steps, the same at any frame rate
local MIN_UP = math.cos(math.rad(Charms.MaxAngle))
local SIDE = math.sin(math.rad(Charms.MaxAngle))
local DOWN = -Vector3.yAxis

-- No further from the gun's own down than MaxAngle.
local function inside(direction: Vector3, gunDown: Vector3): Vector3
	local along = direction:Dot(gunDown)
	if along >= MIN_UP then return direction end
	local side = direction - gunDown * along
	if side.Magnitude < 1e-3 then return gunDown end
	return gunDown * MIN_UP + side.Unit * SIDE
end

return function(yaw: number, up: number?): Swing
	local mount = Charms.Mount + Vector3.new(0, up or 0, 0)
	local turn = CFrame.Angles(0, math.rad(yaw), 0)
	local at: Vector3?, moving = nil, Vector3.zero -- of the loop
	local hanging, speed = DOWN, Vector3.zero -- where the charm is from the loop (length 1), and how fast that changes

	return function(frame: CFrame, dt: number): CFrame
		local loop = (frame * mount).Position
		dt = math.clamp(dt, 1 / 1000, 0.1)
		local was = at or loop
		local now = moving:Lerp((loop - was) / dt, 1 - math.exp(-Charms.Smoothing * dt))
		local push = (now - moving) / dt * Charms.Drag / Charms.Length -- over this whole frame
		local most = Charms.MaxPush
		if push.Magnitude > most then push = push.Unit * most end
		at, moving = loop, now

		local gunDown = -frame.UpVector
		local rest = inside(DOWN, gunDown)
		local left = dt
		while left > 0 do
			local step = math.min(left, STEP)
			left -= step
			speed += ((rest - hanging) * Charms.Pull - push - speed * Charms.Damping) * step
			local moved = hanging + speed * step
			hanging = inside(if moved.Magnitude > 1e-3 then moved.Unit else rest, gunDown)
			speed -= hanging * speed:Dot(hanging)
		end

		local up = -hanging
		local right = frame.RightVector
		right = (right - up * right:Dot(up)).Unit -- never along `up`: that stays within MaxAngle of the gun's
		return frame:ToObjectSpace(CFrame.fromMatrix(loop, right, up) * turn)
	end
end
