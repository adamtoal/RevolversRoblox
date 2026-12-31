--!strict
-- The outfit previews in the shop: the real models on the section's ShopStage, each with its own little act on repeat. Halfway through the
-- act it changes from the Cowboys' red version to the Sheriffs' blue one, or back: one purchase gives both.
-- Nothing here touches Workspace: the joints are worked out by hand, because physics doesn't run in a ViewportFrame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopStage = require(script.Parent:WaitForChild("ShopStage") :: ModuleScript)
local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits") :: ModuleScript)

local FIELD_OF_VIEW = 24
local HIGH = 9.5 -- studs that fit in the card from top to bottom
local GROUND = 0.16 -- how far up the picture the ground is
local PITCH = -0.1
local EYE = CFrame.new(0, HIGH * (0.5 - GROUND), 0) * CFrame.Angles(PITCH, 0, 0) * CFrame.new(0, 0, HIGH / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2)))
local STAND = 3 -- from the ground to the HumanoidRootPart
local SIDES = { "Cowboy", "Sheriff" }
local rad = math.rad

local ShopOutfits = {}

-- Where the body is (studs, degrees) and its joints (degrees). Shoulder X: arm forward and up. Elbow X, Knee -X: bend. Waist, Neck -X: down.
type Pose = { x: number, y: number, z: number, yaw: number, flip: number, joints: { [string]: Vector3 }, ring: Vector3?, ringSize: number }
type Rig = { model: Model, parts: { BasePart }, frames: { CFrame }, placed: { CFrame }, links: { any }, index: { [BasePart]: number } }
type Act = { long: number, swap: number, beats: { { any } }, pose: (Pose, number) -> (), tool: string? }
export type Film = { frame: any, id: string, act: Act, stage: ShopStage.Stage, spot: ShopStage.Spot, rigs: { Rig }, side: number, t: number, onBeat: (string) -> (), onSide: (number) -> (), tool: { BasePart }, on: boolean, pit: any, pitHome: UDim2, pitClear: number, leap: number }

-- Value at time t of a list { time, value, time, value, ... }, easing from one to the next.
local function key(t: number, list: { number }): number
	if t <= list[1] then return list[2] end
	for i = 3, #list, 2 do
		if t < list[i] then
			local u = (t - list[i - 2]) / (list[i] - list[i - 2])
			return list[i - 1] + (list[i + 1] - list[i - 1]) * u * u * (3 - 2 * u)
		end
	end
	return list[#list]
end

local function v(x: number, y: number?, z: number?): Vector3 return Vector3.new(x, y or 0, z or 0) end

-- swap: when it changes colour. beats: { when, what }, passed on for the sparks and dust over the card.
local ACTS: { [string]: Act } = {
	BoneRider = { -- sinks into the ground, climbs out in the other colour, and its skull turns all the way round
		long = 7.4, swap = 1.5, tool = "Grave", beats = { { 0.5, "grave" }, { 1.9, "grave" }, { 2.6, "grave" } },
		pose = function(p, t)
			p.y = key(t, { 0.3, 0, 1.4, -7, 1.7, -7, 3.1, 0 })
			local reach = key(t, { 1.6, 1, 3.2, 1, 3.9, 0 }) * (if t > 1.5 then 1 else 0)
			p.joints.LeftShoulder, p.joints.RightShoulder = v(170 * reach - 6, 0, -10), v(150 * reach - 6 + 8 * math.sin(t * 5) * reach, 0, 10)
			p.joints.Neck = v(key(t, { 4.4, 0, 4.6, 12, 5.9, 12, 6.1, 0 }), key(t, { 4.5, 0, 5.9, 360 }), 0)
			p.joints.Waist = v(0, math.sin(t * 1.7) * 5, 0)
		end,
	},
	StarRider = { -- hops off the moon, slowly turns over and floats back down
		long = 7.2, swap = 1.95, beats = { { 0.55, "moon" }, { 1.95, "star" }, { 3.4, "moon" } },
		pose = function(p, t)
			local crouch = key(t, { 0.1, 0, 0.45, 1, 0.65, 0, 3.3, 0, 3.5, 0.8, 3.9, 0 })
			local float = math.clamp((t - 0.55) / 2.85, 0, 1)
			p.y = 2 * 4 * float * (1 - float) * 0.62 - crouch * 0.55
			p.flip = key(t, { 0.8, 0, 3.1, 360 })
			local open = key(t, { 0.5, 0, 1.2, 1, 2.8, 1, 3.4, 0 })
			local wave = key(t, { 4.2, 0, 4.6, 1, 6.3, 1, 6.7, 0 })
			p.joints.LeftShoulder = v(10 * open, 0, -8 - 62 * open)
			p.joints.RightShoulder = v(10 * open + 150 * wave, 0, 8 + 62 * open + wave * (14 + 16 * math.sin(t * 9)))
			for _, side in { "Left", "Right" } do
				p.joints[side .. "Hip"] = v(48 * crouch + 12 * open, 0, if side == "Left" then -14 * open else 14 * open)
				p.joints[side .. "Knee"] = v(-96 * crouch - 26 * open)
				p.joints[side .. "Ankle"] = v(48 * crouch)
			end
		end,
	},
	Vaquero = { -- stamps, whirls round on the spot, and bows
		long = 7, swap = 1.75, beats = { { 0.4, "stamp" }, { 0.7, "stamp" }, { 1, "stamp" }, { 1.75, "flower" } },
		pose = function(p, t)
			local dance = key(t, { 0.05, 0, 0.3, 1, 2.3, 1, 2.7, 0 })
			p.yaw = key(t, { 1.25, 0, 2.25, 720 })
			local beat = if t < 1.2 then math.max(0, math.sin((t - 0.1) / 0.3 * math.pi)) else 0
			local left = math.floor((t - 0.1) / 0.3) % 2 == 0
			p.joints[if left then "LeftHip" else "RightHip"] = v(38 * beat)
			p.joints[if left then "LeftKnee" else "RightKnee"] = v(-76 * beat)
			local bow = key(t, { 3.1, 0, 3.7, 1, 4.6, 1, 5.3, 0 })
			p.joints.LeftShoulder, p.joints.LeftElbow = v(160 * dance - 30 * bow, 0, -14 * dance - 10), v(38 * dance)
			p.joints.RightShoulder, p.joints.RightElbow = v(35 * dance + 62 * bow, 0, 10 + 18 * dance - 20 * bow), v(70 * dance + 85 * bow)
			p.joints.Waist, p.joints.Neck = v(-42 * bow), v(-18 * bow)
			p.joints.LeftHip = if bow > 0 then v(-14 * bow) else p.joints.LeftHip
		end,
	},
	RodeoStar = { -- swings a lasso overhead and lets the loop fall around herself
		long = 7.6, swap = 3.55, tool = "Rope", beats = { { 3.55, "star" }, { 4.1, "stamp" } },
		pose = function(p, t)
			local up = key(t, { 0.1, 0, 0.6, 1, 3, 1, 3.5, 0 })
			local a = t * 9
			p.joints.RightShoulder = v(166 * up + 9 * math.sin(a) * up, 0, 6 + 12 * math.cos(a) * up)
			p.joints.RightElbow, p.joints.LeftShoulder, p.joints.LeftElbow = v(14 * up), v(-22 * up, 0, -26 * up - 5), v(66 * up)
			p.joints.Waist = v(4 * up, 6 * math.sin(a) * up)
			local cheer = key(t, { 4.5, 0, 4.8, 1, 6.2, 1, 6.6, 0 })
			p.y = math.abs(math.sin((t - 4.8) * 5.6)) * 0.55 * (if t > 4.8 and t < 6.2 then 1 else 0)
			p.joints.LeftShoulder += v(150 * cheer, 0, -16 * cheer)
			p.joints.RightShoulder += v(150 * cheer, 0, 16 * cheer)
			if t > 0.35 and t < 4.4 then
				p.ringSize = key(t, { 0.35, 0.05, 0.9, 1, 4.1, 1, 4.4, 0.05 })
				p.ring = v(0.3 * math.cos(a) * up, key(t, { 3, 3.75, 4.1, -2.9 }), 0.3 * math.sin(a) * up)
			end
		end,
	},
	Bandit = { -- creeps away on tiptoe, vanishes in smoke and comes back from the other side
		long = 7.8, swap = 2.35, beats = { { 0.35, "stamp" }, { 1.95, "smoke" }, { 5.2, "stamp" } },
		pose = function(p, t)
			local creep = key(t, { 0.3, 0, 0.6, 1, 4.1, 1, 4.4, 0 })
			p.x = if t < 2.35 then key(t, { 0.4, 0, 2.3, 0.35 }) else key(t, { 2.4, -0.35, 4.3, 0 })
			p.yaw = key(t, { 0.3, 0, 0.6, 62, 4.1, 62, 4.5, 0 })
			local a = t * 7.5
			for i, side in { "Left", "Right" } do
				local s = math.sin(a + i * math.pi)
				p.joints[side .. "Hip"], p.joints[side .. "Knee"] = v((16 + 34 * s) * creep), v(-(34 + 30 * math.max(0, math.cos(a + i * math.pi))) * creep)
				p.joints[side .. "Ankle"] = v(-14 * creep)
				p.joints[side .. "Shoulder"], p.joints[side .. "Elbow"] = v((62 + 10 * s) * creep, 0, if i == 1 then -6 else 6), v(84 * creep)
			end
			p.y = -0.32 * creep + 0.1 * math.abs(math.sin(a)) * creep
			p.joints.Waist = v(-16 * creep)
			-- Looks both ways, then folds his arms.
			local cross = key(t, { 5.5, 0, 5.9, 1, 7.3, 1, 7.7, 0 })
			p.joints.Neck = v(0, key(t, { 1, 0, 1.3, -50, 1.7, -50, 2, 0, 4.5, 0, 4.7, 42, 5, 42, 5.25, -42, 5.5, 0 }))
			if cross > 0 then
				p.joints.LeftShoulder, p.joints.RightShoulder = v(48 * cross, 28 * cross, -6), v(56 * cross, -28 * cross, 6)
				p.joints.LeftElbow, p.joints.RightElbow = v(92 * cross), v(88 * cross)
			end
		end,
	},
	BountyHunter = { -- a duel: his back to you, hand by his hip, then he whips round and "fires"
		long = 6.8, swap = 2.55, beats = { { 2.75, "shot" }, { 2.8, "stamp" } },
		pose = function(p, t)
			p.yaw = key(t, { 0.3, 0, 0.9, 180, 2.45, 180, 2.68, 360 })
			local ready = key(t, { 0.9, 0, 1.2, 1, 2.45, 1, 2.6, 0 })
			local aim = key(t, { 2.5, 0, 2.7, 1, 3.7, 1, 4.1, 0 })
			local kick = if t > 2.75 then math.exp(-(t - 2.75) * 7) * aim else 0
			local blow = key(t, { 3.9, 0, 4.3, 1, 5, 1, 5.4, 0 })
			p.joints.RightShoulder = v(-24 * ready + 88 * aim + 34 * kick + 78 * blow, 0, 6 + 22 * ready - 14 * blow)
			p.joints.RightElbow = v(40 * ready + 14 * kick + 92 * blow + 8 * math.sin(t * 22) * ready)
			p.joints.LeftShoulder = v(-20 * aim, 0, -6 - 16 * ready - 12 * aim)
			for i, side in { "Left", "Right" } do p.joints[side .. "Hip"] = v(0, 0, (if i == 1 then -10 else 10) * math.max(ready, aim)) end
			p.joints.Waist = v(5 * kick, 10 * aim)
			p.joints.Neck = v(-9 * blow, -10 * aim)
		end,
	},
	Engineer = { -- pulls the whistle twice; the steam hides him for a moment
		long = 7.2, swap = 2.7, beats = { { 0.9, "steam" }, { 1.75, "steam" }, { 2.35, "cloud" } },
		pose = function(p, t)
			local up = key(t, { 0.2, 0, 0.6, 1, 2.2, 1, 2.7, 0 })
			local pull = key(t, { 0.75, 0, 0.9, 1, 1.25, 1, 1.45, 0, 1.6, 0, 1.75, 1, 2.1, 1, 2.3, 0 })
			p.joints.RightShoulder, p.joints.RightElbow = v(172 * up - 26 * pull, 0, 8), v(8 * up + 74 * pull)
			p.y = -0.12 * pull
			for _, side in { "Left", "Right" } do p.joints[side .. "Hip"], p.joints[side .. "Knee"], p.joints[side .. "Ankle"] = v(20 * pull), v(-40 * pull), v(20 * pull) end
			-- A proud hand on the bib, and rocking on his heels.
			local proud = key(t, { 3.6, 0, 4.1, 1, 6.4, 1, 6.9, 0 })
			p.joints.LeftShoulder, p.joints.LeftElbow = v(34 * proud, 0, -6 - 10 * proud), v(112 * proud)
			if proud > 0 then p.joints.RightShoulder, p.joints.RightElbow = v(34 * proud, 0, 6 + 10 * proud), v(112 * proud) end
			p.flip = 3.5 * math.sin((t - 4.1) * 5) * proud
		end,
	},
	Prospector = { -- three swings of the pickaxe and he strikes gold
		long = 7.4, swap = 3.05, tool = "Pickaxe", beats = { { 0.95, "rock" }, { 1.95, "rock" }, { 2.95, "gold" } },
		pose = function(p, t)
			local dig = key(t, { 0.05, 0, 0.3, 1, 3.3, 1, 3.7, 0 })
			local c = t % 1
			local swing = if t < 3.3 then key(c, { 0, 0, 0.62, 1, 0.8, 1, 0.95, 0, 1, 0 }) else 0
			p.yaw = -46 * dig
			for i, side in { "Left", "Right" } do
				p.joints[side .. "Shoulder"], p.joints[side .. "Elbow"] = v((52 + 104 * swing) * dig, 0, (if i == 1 then 12 else -10) * dig), v(22 * dig)
				p.joints[side .. "Hip"], p.joints[side .. "Knee"], p.joints[side .. "Ankle"] = v((if i == 1 then 32 else 2) * dig), v(-24 * dig), v(if i == 1 then -6 * dig else 20 * dig)
			end
			p.y = -0.16 * dig
			p.joints.Waist = v((-30 + 38 * swing) * dig)
			local joy = key(t, { 3.8, 0, 4.05, 1, 5.8, 1, 6.2, 0 })
			if joy > 0 then
				p.y = math.abs(math.sin((t - 4) * 6.4)) * 0.8 * joy
				p.joints.LeftShoulder, p.joints.RightShoulder = v(158 * joy, 0, -20 * joy), v(158 * joy, 0, 20 * joy)
				p.joints.LeftHip, p.joints.RightHip = v(0, 0, -10 * joy), v(0, 0, 10 * joy)
			end
		end,
	},
}

---------------------------------------------------------------- bodies

local function newRig(outfit: string, side: string): Rig
	local model = Outfits.model(outfit, side):Clone()
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local children: { [BasePart]: { any } } = {}
	local function link(from: Instance?, to: Instance?, a: CFrame, b: CFrame, name: string?)
		if from == nil or to == nil then return end
		local list = children[from :: BasePart] or {}
		children[from :: BasePart] = list
		table.insert(list, { to = to, a = a, b = b:Inverse(), name = name })
	end
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			link(d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment0.CFrame, d.Attachment1.CFrame, d.Name)
		elseif d:IsA("Weld") then
			link(d.Part0, d.Part1, d.C0, d.C1)
			link(d.Part1, d.Part0, d.C1, d.C0)
		end
	end
	-- From the root outwards, so whatever a part hangs on is always placed before it.
	local rig: Rig = { model = model, parts = { root }, frames = { CFrame.identity }, placed = {}, links = { false }, index = { [root] = 1 } }
	local at = 1
	while at <= #rig.parts do
		for _, one in children[rig.parts[at]] or {} do
			if rig.index[one.to] then continue end
			table.insert(rig.parts, one.to)
			table.insert(rig.frames, CFrame.identity)
			table.insert(rig.links, { from = at, a = one.a, b = one.b, name = one.name })
			rig.index[one.to] = #rig.parts
		end
		at += 1
	end
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Constraint") or d:IsA("JointInstance") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") -- stays: it draws the clothes
	if humanoid then
		humanoid.EvaluateStateMachine = false
		humanoid.DisplayDistanceType, humanoid.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	return rig
end

local function newPart(parent: Instance, size: Vector3, color: string, material: Enum.Material): BasePart
	local part = Instance.new("Part")
	part.Anchored, part.Size, part.Color, part.Material, part.Parent = true, size, Color3.fromHex(color), material, parent
	return part
end

local AWAY = ShopStage.AWAY

local ROPE = 26 -- pieces in the lasso's loop, plus one from the hand to it
local ROPE_SIZE = 1.9

local function newTool(kind: string?, world: WorldModel): { BasePart }
	local parts = {}
	if kind == "Rope" then
		for _ = 1, ROPE + 1 do table.insert(parts, newPart(world, Vector3.new(0.13, 0.13, 1), "d9b878", Enum.Material.SmoothPlastic)) end
	elseif kind == "Pickaxe" then
		parts = {
			newPart(world, Vector3.new(0.2, 0.2, 3.3), "8a5630", Enum.Material.SmoothPlastic),
			newPart(world, Vector3.new(0.26, 0.34, 0.4), "6c7684", Enum.Material.SmoothPlastic),
			newPart(world, Vector3.new(0.2, 1.15, 0.24), "9aa6b4", Enum.Material.SmoothPlastic),
			newPart(world, Vector3.new(0.2, 1.15, 0.24), "9aa6b4", Enum.Material.SmoothPlastic),
		}
	elseif kind == "Grave" then -- fresh earth in front of the feet, hiding what is under the ground
		parts[1] = newPart(world, Vector3.new(4.9, 2.7, 2.6), "347c70", Enum.Material.Sand)
		local ball = Instance.new("SpecialMesh")
		ball.MeshType, ball.Parent = Enum.MeshType.Sphere, parts[1]
	end
	return parts
end

local function rod(from: Vector3, to: Vector3): (CFrame, number)
	return CFrame.lookAt((from + to) / 2, to, if math.abs((to - from).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis), (to - from).Magnitude
end

local function placeTool(film: Film, pose: Pose, rig: Rig, shown: boolean)
	local parts = film.tool
	if #parts == 0 then return end
	local model: any = rig.model
	local hand = rig.frames[rig.index[model.RightHand]]
	local function put(frame: CFrame): CFrame return ShopStage.put(film.spot, frame) end
	if film.act.tool == "Grave" then
		parts[1].CFrame = film.spot.move * CFrame.new(0, -1, 1.7) -- never put away: its middle is below the card while the figure leaps out
		return
	end
	if film.act.tool == "Rope" then
		local ring, size = pose.ring, pose.ringSize * ROPE_SIZE
		for i, part in parts do
			if ring == nil or not shown then
				part.CFrame = AWAY
				continue
			end
			local middle = ring + Vector3.new(0, STAND, 0)
			local function on(k: number): Vector3 return middle + Vector3.new(math.cos(k) * size, math.sin(k * 2 + film.t * 6) * 0.08, math.sin(k) * size) end
			local spin = film.t * 9
			local frame, long
			if i > ROPE then
				if pose.ring and pose.ring.Y < 3 then -- let go
					part.CFrame = AWAY
					continue
				end
				frame, long = rod(hand.Position, on(spin))
			else
				frame, long = rod(on(spin + i / ROPE * math.pi * 2), on(spin + (i + 1) / ROPE * math.pi * 2))
			end
			part.CFrame, part.Size = put(frame), Vector3.new(0.13, 0.13, long * 1.08)
		end
	else
		shown = shown and film.t > 0.12 and film.t < 3.45
		local grip = hand * CFrame.new(0, -0.15, 0) * CFrame.new(0, 0, -0.95) -- the handle lies across the palm, its head in front
		local head = grip * CFrame.new(0, 0, -1.5)
		parts[1].CFrame = if shown then put(grip) else AWAY
		parts[2].CFrame = if shown then put(head) else AWAY
		parts[3].CFrame = if shown then put(head * CFrame.new(0, 0.62, 0.09) * CFrame.Angles(rad(14), 0, 0)) else AWAY
		parts[4].CFrame = if shown then put(head * CFrame.new(0, -0.62, 0.09) * CFrame.Angles(rad(-14), 0, 0)) else AWAY
	end
end

---------------------------------------------------------------- the card

local function setSide(film: Film, side: number)
	film.side = side
	-- The other version waits out of sight: taken out of the world, its clothes would be grey for a moment every time it comes back.
	for i, rig in film.rigs do
		if i ~= side then film.stage.world:BulkMoveTo(rig.parts, table.create(#rig.parts, AWAY), Enum.BulkMoveMode.FireCFrameChanged) end
	end
	film.onSide(side)
end

-- index: its place in the shop, so neighbours don't act in step.
function ShopOutfits.film(stage: ShopStage.Stage, frame: GuiObject, id: string, index: number, onBeat: (string) -> (), onSide: (number) -> ()): Film
	local act, pit = ACTS[id], (frame :: any).Parent.Pit
	return { pit = pit, pitHome = pit.Position, pitClear = pit.ImageTransparency, frame = frame, id = id, act = act, stage = stage, spot = ShopStage.spot(stage, frame, EYE, HIGH, 0), leap = 0, rigs = {}, side = 1, t = act.long - 0.4 - (index * 1.9) % 2.4, onBeat = onBeat, onSide = onSide, tool = {}, on = false }
end

function ShopOutfits.play(film: Film)
	if film.on then return end
	film.on = true
	if #film.rigs == 0 then -- made the first time the card is seen
		for i, side in SIDES do
			film.rigs[i] = newRig(film.id, side)
			film.rigs[i].model.Parent = film.stage.world
		end
		film.tool = newTool(film.act.tool, film.stage.world)
	end
	setSide(film, film.side)
end

function ShopOutfits.stop(film: Film)
	film.on = false
end

-- still: for players who asked for less movement.
function ShopOutfits.step(film: Film, dt: number, still: boolean)
	if not film.on then return end
	local act, before = film.act, film.t
	if not still then film.t += dt end
	if film.t >= act.long then
		film.t -= act.long
		before = -1
	end
	local t = if still then 0 else film.t
	if before < act.swap and t >= act.swap then setSide(film, 3 - film.side) end
	for _, beat in act.beats do
		if before < beat[1] and t >= beat[1] then film.onBeat(beat[2]) end
	end

	local breath = math.sin(os.clock() * 2)
	local pose: Pose = { x = 0, y = 0, z = 0, yaw = 0, flip = 0, ringSize = 0, joints = { LeftShoulder = v(-4, 0, -5), RightShoulder = v(-4, 0, 5), LeftHip = v(0, 0, -3), RightHip = v(0, 0, 3) } :: any }
	act.pose(pose, t)
	local rig = film.rigs[film.side]
	local calm = if still then 0 else 1
	-- Turned a little so both the front and a side show; it sways while nothing else happens.
	rig.frames[1] = CFrame.new(pose.x, STAND + pose.y, pose.z) * CFrame.Angles(0, math.pi + rad(-14 + 7 * math.sin(os.clock() * 0.8) * calm + pose.yaw), 0) * CFrame.Angles(rad(pose.flip), 0, 0)
	for i = 2, #rig.parts do
		local link = rig.links[i]
		local turn = link.name and pose.joints[link.name]
		if link.name == "Waist" then turn = (turn or Vector3.zero) + Vector3.new(breath * 1.4 * calm, 0, 0) end
		rig.frames[i] = if turn then rig.frames[link.from] * link.a * CFrame.Angles(rad(turn.X), rad(turn.Y), rad(turn.Z)) * link.b else rig.frames[link.from] * link.a * link.b
	end
	film.spot = ShopStage.spot(film.stage, film.frame, EYE, HIGH, film.leap)
	for i, frame in rig.frames do rig.placed[i] = ShopStage.put(film.spot, frame) end
	film.stage.world:BulkMoveTo(rig.parts, rig.placed, Enum.BulkMoveMode.FireCFrameChanged)
	placeTool(film, pose, rig, not still)
	local pit = film.pit -- the shadow under the feet
	pit.Position = film.pitHome + UDim2.fromScale(pose.x * film.frame.AbsoluteSize.Y / HIGH / film.frame.Parent.AbsoluteSize.X, 0)
	pit.ImageTransparency = math.clamp(film.pitClear + math.abs(pose.y) * 0.22, 0, 1)
end

return ShopOutfits
