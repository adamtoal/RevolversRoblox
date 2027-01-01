--!strict
-- Moves one character of a winner show (Config/WinnerShows): works out every joint at a given time, so a slow frame never makes it drift.
--   local rig = WinnerRig.new(character, motor, show, who, at, home, facing)   rig.pose(t)   rig.hatAt(t)
-- at: where the show is, the camera on its -Z side. home and facing: where this one's middle stands in there, and its turn.
-- Angles are the ones of the Blender file the moves were made in: x forward and back (- is up), y to the side, z the turn.

local LEG = 1.93 -- studs from the hip to the ankle
local FINGER = CFrame.new(0, 0.07, -0.44) -- the trigger guard, seen from the grip
local GUN_MIDDLE, HAT_MIDDLE = CFrame.new(0, 0.3, -0.7), CFrame.new(0, 0.63, 0) -- from the gun's Frame, from the head
local KICK = 26 -- degrees a shot throws the arm up
local TUMBLE = Vector3.new(-0.75, 0, 0.25).Unit
local OVERHEAD = Vector3.new(0, 5.5, 0) -- where they look for the hat before they shoot at it

local REST: { [string]: any } = {
	RS = Vector3.new(4, 7, 0), RE = Vector3.new(-14, 0, 0), RH = Vector3.zero, LS = Vector3.new(4, -7, 0), LE = Vector3.new(-14, 0, 0), LH = Vector3.zero,
	N = Vector3.zero, B = Vector3.zero, RL = Vector3.new(0, 3, 0), LL = Vector3.new(0, -3, 0), RA = Vector3.zero, LA = Vector3.zero,
	Up = 0, Yaw = 0, Squat = 0, Spin = 0, Aim = 0, Kick = 0, Cylinder = 0,
}
local EASE: { [string]: (number) -> number } = {
	lin = function(x) return x end,
	io = function(x) return x * x * (3 - 2 * x) end,
	out = function(x) return 1 - (1 - x) ^ 3 end,
	inn = function(x) return x * x end,
	back = function(x) return 1 + 2.4 * (x - 1) ^ 3 + 1.4 * (x - 1) ^ 2 end,
}

type Key = { at: number, value: any, ease: string }

local WinnerRig = {}

local function turn(a: Vector3): CFrame
	return CFrame.Angles(0, math.rad(a.Z), 0) * CFrame.Angles(0, 0, math.rad(a.Y)) * CFrame.Angles(math.rad(-a.X), 0, 0)
end

local function tracksOf(show: any, who: number): { [string]: { Key } }
	local tracks: { [string]: { Key } } = {}
	local function add(name: string, from: number, time: number, ease: string, value: any)
		local keys = tracks[name]
		if keys == nil then
			keys = { { at = 0, value = REST[name], ease = "lin" } }
			tracks[name] = keys
		end
		local last = keys[#keys]
		if from > last.at then table.insert(keys, { at = from, value = last.value, ease = "lin" }) end
		table.insert(keys, { at = from + time, value = value, ease = ease })
	end
	for _, step in show.Moves[who] do
		for name, value in step[4] do add(name, step[1], step[2], step[3], value) end
	end
	local mine = {}
	for _, fire in show.Fire do
		if fire[2] == who then table.insert(mine, fire[1]) end
	end
	for i, at in mine do
		local calm = math.min(0.27, (mine[i + 1] or math.huge) - at - 0.05) -- down again before the next one
		add("Kick", at, 0.045, "out", KICK)
		add("Kick", at + 0.045, calm, "io", 0)
		add("Cylinder", at + 0.1, 0.12, "out", -60 * i)
	end
	return tracks
end

function WinnerRig.new(character: any, motor: Motor6D, show: any, who: number, at: CFrame, home: Vector3, facing: number): any
	local tracks = tracksOf(show, who)
	local joints: { [string]: any } = {}
	local hats: { { weld: Weld, rest: CFrame } } = {}
	for _, d in character:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			joints[d.Name] = { joint = d, from = (d.Attachment0 :: Attachment).CFrame, to = (d.Attachment1 :: Attachment).CFrame:Inverse() }
		elseif d:IsA("Weld") and d.Part1 and (d.Part1.Name == "Hat" or d.Part1.Name == "HatBand") then
			table.insert(hats, { weld = d, rest = d.C0 })
		end
	end
	local gun = (motor.Part1 :: BasePart).Parent :: any
	local cylinder = gun:FindFirstChild("Crane") and gun.Crane:FindFirstChild("Cylinder")
	local grip, ungrip = motor.C0, motor.C1:Inverse()

	-- The barrel, seen from the shoulder with a straight arm.
	local function rest(name: string): CFrame return joints[name].from * joints[name].to end
	local barrel = joints.RightShoulder.to * rest("RightElbow") * rest("RightWrist") * grip * ungrip * gun.Frame.Muzzle.CFrame
	local beside = barrel.Position - barrel.LookVector * barrel.Position:Dot(barrel.LookVector)

	local function read(name: string, t: number): any
		local keys = tracks[name]
		if keys == nil then return REST[name] end
		for i = 2, #keys do
			local a, b = keys[i - 1], keys[i]
			if t <= b.at then
				local part = if b.at > a.at then EASE[b.ease](math.clamp((t - a.at) / (b.at - a.at), 0, 1)) else 1
				return a.value + (b.value - a.value) * part
			end
		end
		return keys[#keys].value
	end

	local function target(t: number): Vector3
		if show.Target then return home * Vector3.yAxis + show.Target[who] end
		for i, way in show.Ways do -- the hat, where this one will hit it
			if show.Fire[i][2] == who then return home * Vector3.yAxis + (if t > way[1] - 0.2 then way[2] else OVERHEAD:Lerp(way[2], 0.6)) end
		end
		return home * Vector3.yAxis + OVERHEAD
	end

	local function solve(t: number): any
		local squat = read("Squat", t)
		local breath = math.sin(t * 2.4 + who * 1.7)
		local root = CFrame.new(home + Vector3.yAxis * (read("Up", t) - LEG * (1 - math.cos(math.rad(squat)))))
			* CFrame.Angles(0, facing + math.rad(read("Yaw", t)), 0)
		local aim, kick = math.clamp(read("Aim", t), 0, 1), read("Kick", t)
		local moves: { [string]: CFrame } = {
			Waist = turn(read("B", t)),
			Neck = turn(read("N", t) + Vector3.new(breath * 1.2, 0, math.sin(t * 0.9 + who) * 2.5)),
			LeftShoulder = turn(read("LS", t) + Vector3.new(breath * 1.6, 0, 0)), LeftElbow = turn(read("LE", t)), LeftWrist = turn(read("LH", t)),
			RightShoulder = turn(read("RS", t) + Vector3.new(breath * 1.6, 0, 0)), RightElbow = turn(read("RE", t) * (1 - aim) + Vector3.new(-kick * 0.45, 0, 0)), RightWrist = turn(read("RH", t)),
			RightHip = turn(read("RL", t) - Vector3.new(squat, 0, 0)), LeftHip = turn(read("LL", t) - Vector3.new(squat, 0, 0)),
			RightKnee = turn(Vector3.new(2 * squat, 0, 0)), LeftKnee = turn(Vector3.new(2 * squat, 0, 0)), RightAnkle = turn(read("RA", t) - Vector3.new(squat, 0, 0)), LeftAnkle = turn(read("LA", t) - Vector3.new(squat, 0, 0)),
		}
		local function link(name: string, from: CFrame): CFrame return from * joints[name].from * (moves[name] or CFrame.identity) * joints[name].to end
		local chest = link("Waist", link("Root", root))
		if aim > 0 then
			-- The barrel sits beside the shoulder: turn the arm until the barrel itself points there.
			local shoulder, goal = chest * joints.RightShoulder.from, target(t)
			local way = shoulder.Rotation
			for _ = 1, 4 do way = CFrame.lookAt(shoulder.Position + way * beside, goal).Rotation * barrel.Rotation:Inverse() end
			moves.RightShoulder = moves.RightShoulder:Lerp(shoulder.Rotation:Inverse() * way, aim)
		end
		moves.RightShoulder *= turn(Vector3.new(-kick, 0, 0))
		local hand = link("RightWrist", link("RightElbow", link("RightShoulder", chest)))
		local spin = FINGER * CFrame.Angles(math.rad(read("Spin", t)), 0, 0) * FINGER:Inverse()
		return {
			root = root, moves = moves, head = link("Neck", chest), left = link("LeftWrist", link("LeftElbow", link("LeftShoulder", chest))),
			hand = hand, spin = spin, gun = hand * grip * spin * ungrip,
		}
	end

	local function io(from: number, to: number, t: number): number return EASE.io(math.clamp((t - from) / (to - from), 0, 1)) end

	local toss = show.Toss and show.Toss[who]
	local thrown, caught
	if toss then thrown, caught = solve(toss[1]).gun, solve(toss[2]).gun end
	local function flying(t: number): CFrame
		local part = (t - toss[1]) / (toss[2] - toss[1])
		local a, b = (thrown * GUN_MIDDLE).Position, (caught * GUN_MIDDLE).Position
		return CFrame.new(a:Lerp(b, part) + Vector3.new(0, 4 * toss[3] * part * (1 - part), 0)) * CFrame.Angles(math.rad(360 * toss[4] * part), 0, 0)
			* thrown.Rotation:Lerp(caught.Rotation, io(toss[1], toss[2], t)) * GUN_MIDDLE:Inverse()
	end

	local rig = {}

	-- Where the head would be for the hat to sit on it: on the head, in the left hand, in the air.
	local held, letGo, landed
	local ways: { { any } } = {}
	local hatShow = show.Ways and who == 1
	if hatShow then
		local grab = solve(show.Grab)
		held = grab.left:ToObjectSpace(grab.head)
		letGo, landed = solve(show.Let).left * held, solve(show.Land).head
		ways = { { show.Let, (letGo * HAT_MIDDLE).Position } }
		for _, way in show.Ways do table.insert(ways, { way[1], home * Vector3.yAxis + way[2] }) end
		table.insert(ways, { show.Land, (landed * HAT_MIDDLE).Position })
	end
	local function hatFrame(t: number, now: any): CFrame
		if not hatShow or t <= show.Grab or t >= show.Land then return now.head end
		if t <= show.Let then return now.left * held end
		local i = 1
		while t > ways[i + 1][1] do i += 1 end
		local time, x = ways[i + 1][1] - ways[i][1], t - ways[i][1]
		local part = x / time
		local position = ways[i][2]:Lerp(ways[i + 1][2], part) + Vector3.new(0, show.Gravity / 2 * x * (time - x), 0)
		local degrees = math.lerp(show.Tumble[i], show.Tumble[i + 1], if i == #ways - 1 then EASE.out(part) else part)
		local whole = io(show.Let, show.Land, t)
		return CFrame.new(position) * letGo.Rotation:Lerp(landed.Rotation, whole) * CFrame.fromAxisAngle(TUMBLE, math.rad(degrees)) * CFrame.Angles(0, math.rad(720 * whole), 0) * HAT_MIDDLE:Inverse()
	end

	function rig.hatAt(t: number): Vector3 return at * (hatFrame(t, solve(t)) * HAT_MIDDLE).Position end

	function rig.pose(t: number)
		local now = solve(t)
		character.HumanoidRootPart.CFrame = at * now.root
		for name, item in joints do item.joint.Transform = now.moves[name] or CFrame.identity end
		if toss and t > toss[1] and t < toss[2] then
			motor.Transform = (now.hand * grip):ToObjectSpace(flying(t) * ungrip:Inverse())
		else
			motor.Transform = now.spin
		end
		if cylinder and cylinder:IsA("Motor6D") then cylinder.Transform = CFrame.Angles(0, 0, math.rad(read("Cylinder", t))) end
		if hatShow then
			local away = now.head:ToObjectSpace(hatFrame(t, now))
			for _, hat in hats do hat.weld.C0 = away * hat.rest end
		end
	end

	return rig
end

return WinnerRig
