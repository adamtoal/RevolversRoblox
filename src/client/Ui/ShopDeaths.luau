--!strict
-- The death previews in the shop: the real deaths (Assets.Effects.DeathEffects), played on repeat.
-- They play in the card's own ViewportFrame, which isn't shown; a copy of every part follows on the section's ShopStage.
-- DeathEffects only moves parts and looks for ground in Workspace, so each card gets its own invisible floor far above the map.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ShopStage = require(script.Parent:WaitForChild("ShopStage") :: ModuleScript)

local LANE = Vector3.new(60, 0, 0) -- between the floors
local PLACE = Vector3.new(400, 3600, 0) -- away from the stages of the other menus
local STAND, REST = 0.8, 0.45 -- seconds standing before, and nothing after
local FIELD_OF_VIEW = 24
local HIGH: { [string]: number } = { Undertaker = 14.9, Blowback = 12.5, Timber = 11.9, Spinout = 12.6 } -- studs that fit in the card from top to bottom
local FOLLOW = 11 -- how quickly the camera keeps up with the body
local GROUND = 0.18 -- how far up the picture the ground is
local PITCH, YAW = -0.12, 0.1

local ShopDeaths = {}

type Film = { frame: any, name: string, place: Vector3, floor: Part, world: WorldModel, onDust: () -> (), thread: thread?, view: CFrame, body: any, x: number, high: number, stage: ShopStage.Stage, copied: any, copy: Model?, twins: { [any]: any }, leap: number }

function ShopDeaths.film(stage: ShopStage.Stage, frame: ViewportFrame, name: string, index: number, onDust: () -> ()): Film
	local place = PLACE + LANE * index
	local floor = Instance.new("Part")
	floor.Name, floor.Anchored, floor.Transparency, floor.CanTouch, floor.CastShadow = "ShopFloor", true, 1, false, false
	floor.Size, floor.Position = Vector3.new(50, 1, 50), place - Vector3.yAxis * 0.5
	local world = Instance.new("WorldModel")
	world.Parent = frame
	local high = HIGH[name] or 10
	local distance = high / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2))
	local view = CFrame.new(place + Vector3.yAxis * high * (0.5 - GROUND)) * CFrame.Angles(0, YAW, 0) * CFrame.Angles(PITCH, 0, 0) * CFrame.new(0, 0, distance)
	return { frame = frame, name = name, place = place, floor = floor, world = world, onDust = onDust, thread = nil, view = view, body = nil, x = 0, high = high, stage = stage, copied = nil, copy = nil, twins = {}, leap = 0 }
end

-- A character that stands and breathes. feet: the ground under it, and which way it looks.
function ShopDeaths.figure(template: any, world: Instance, feet: CFrame): any
	local victim = template:Clone()
	victim:SetAttribute("Template", template.Name)
	local idle = Instance.new("Animation")
	idle.AnimationId = template.Animate.idle:FindFirstChildOfClass("Animation").AnimationId
	for _, d in victim:GetDescendants() do
		if d:IsA("LuaSourceContainer") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = d.Name == "HumanoidRootPart" end
	end
	local humanoid = victim:FindFirstChildOfClass("Humanoid")
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType, humanoid.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	local root = victim.HumanoidRootPart :: BasePart
	victim:PivotTo(feet * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0) * root.CFrame:ToObjectSpace(victim:GetPivot()))
	victim.Parent = world
	local animator = victim:FindFirstChildWhichIsA("Animator", true)
	if animator then animator:LoadAnimation(idle):Play(0) end
	return victim
end

local function clean(copy: Instance)
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Constraint") or d:IsA("JointInstance") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end
	end
end

local function dropCopy(film: Film)
	if film.copy then film.copy:Destroy() end
	film.copy, film.copied = nil, nil
	table.clear(film.twins)
end

local function follow(film: Film, spot: ShopStage.Spot)
	local body, twins = film.body, film.twins
	if film.copied ~= body then
		dropCopy(film)
		local numbered = {}
		for _, d in body:GetDescendants() do
			if not (d:IsA("BasePart") or d:IsA("Decal")) then continue end
			table.insert(numbered, d)
			d:SetAttribute("Twin", #numbered) -- a clone doesn't keep the order of its descendants
		end
		local copy = body:Clone()
		for _, d in copy:GetDescendants() do
			local i = d:GetAttribute("Twin")
			if i then twins[numbered[i]] = d end
		end
		clean(copy)
		copy.Parent = film.stage.world
		film.copy, film.copied = copy, body
	end
	for _, d in body:GetDescendants() do -- a coffin or loose earth only turns up later
		if twins[d] or not d:IsA("BasePart") then continue end
		local twin = d:Clone()
		clean(twin)
		twin.Anchored, twin.Parent = true, film.copy
		twins[d] = twin
	end
	local parts, frames = {}, {}
	for d, twin in twins do
		twin.LocalTransparencyModifier = d.LocalTransparencyModifier
		if not d:IsA("BasePart") then continue end
		if twin.Size ~= d.Size then twin.Size = d.Size end
		if twin.Transparency ~= d.Transparency then twin.Transparency = d.Transparency end
		table.insert(parts, twin)
		table.insert(frames, if d:IsDescendantOf(body) then ShopStage.put(spot, d.CFrame) else ShopStage.AWAY)
	end
	film.stage.world:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Keeps the body in the middle of the card, wherever the shot sends it.
function ShopDeaths.step(film: Film, dt: number)
	local hips = film.body and film.body:FindFirstChild("LowerTorso")
	if film.body and film.body.Parent == nil then dropCopy(film) end -- over
	if hips == nil or math.abs(hips.Position.X - film.place.X) > LANE.X / 2 then return end -- a new death is only put in its place a frame later
	film.x += (hips.Position.X - film.place.X - film.x) * (1 - math.exp(-FOLLOW * dt))
	follow(film, ShopStage.spot(film.stage, film.frame, film.view + Vector3.xAxis * film.x, film.high, film.leap))
end

function ShopDeaths.play(film: Film)
	if film.thread then return end
	film.floor.Parent = Workspace
	local effects = (ReplicatedStorage :: any).Assets.Effects.DeathEffects
	local death = require(effects[film.name]) :: any
	film.thread = task.spawn(function()
		while true do
			local victim = ShopDeaths.figure((ReplicatedStorage :: any).Assets.Characters.Cowboy, film.world, CFrame.new(film.place) * CFrame.Angles(0, math.pi, 0))
			film.body, film.x = victim, 0
			task.wait(STAND)
			local body = require(effects).play(victim, film.place + Vector3.new(-10, 3, 3), film.name)
			victim:Destroy()
			if body == nil then return end
			body.Parent, film.body = film.world, body -- DeathEffects keeps moving it in there
			local waited = 0
			for _, at in death.dust or {} do
				task.wait(math.max(0, at - waited))
				waited = math.max(waited, at)
				film.onDust()
			end
			task.wait(math.max(0, death.life + REST - waited))
		end
	end)
end

function ShopDeaths.stop(film: Film)
	if film.thread == nil then return end
	task.cancel(film.thread)
	film.thread = nil
	film.body = nil
	dropCopy(film)
	film.world:ClearAllChildren() -- a death without its body stops by itself
	film.floor.Parent = nil
end

return ShopDeaths
