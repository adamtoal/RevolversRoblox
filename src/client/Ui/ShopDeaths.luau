--!strict
-- The death previews in the shop: the real deaths (Assets.Effects.DeathEffects), played on repeat inside a ViewportFrame.
-- DeathEffects only moves parts and looks for ground in Workspace, so each card gets its own invisible floor far above the map.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LANE = Vector3.new(60, 0, 0) -- between the floors
local PLACE = Vector3.new(400, 3600, 0) -- away from the stages of the other menus
local STAND, REST = 0.8, 0.45 -- seconds standing before, and nothing after
local FIELD_OF_VIEW = 24
local HIGH: { [string]: number } = { Undertaker = 14.9, Blowback = 12.5, Timber = 11.9, Spinout = 12.6 } -- studs that fit in the card from top to bottom
local FOLLOW = 7 -- how quickly the camera keeps up with the body
local GROUND = 0.18 -- how far up the picture the ground is
local PITCH, YAW = -0.12, 0.1

local ShopDeaths = {}

type Film = { frame: any, name: string, place: Vector3, floor: Part, world: WorldModel, onDust: () -> (), thread: thread?, view: CFrame, body: any, x: number }

function ShopDeaths.film(frame: ViewportFrame, name: string, index: number, onDust: () -> ()): Film
	local place = PLACE + LANE * index
	local floor = Instance.new("Part")
	floor.Name, floor.Anchored, floor.Transparency, floor.CanTouch, floor.CastShadow = "ShopFloor", true, 1, false, false
	floor.Size, floor.Position = Vector3.new(50, 1, 50), place - Vector3.yAxis * 0.5
	local world = Instance.new("WorldModel")
	world.Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	local high = HIGH[name] or 10
	local distance = high / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2))
	local view = CFrame.new(place + Vector3.yAxis * high * (0.5 - GROUND)) * CFrame.Angles(0, YAW, 0) * CFrame.Angles(PITCH, 0, 0) * CFrame.new(0, 0, distance)
	camera.CFrame, camera.Parent = view, frame
	frame.CurrentCamera = camera
	return { frame = frame, name = name, place = place, floor = floor, world = world, onDust = onDust, thread = nil, view = view, body = nil, x = 0 }
end

local function newVictim(film: Film): Model
	local template = (ReplicatedStorage :: any).Assets.Characters.Cowboy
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
	victim:PivotTo(CFrame.new(film.place + Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2)) * CFrame.Angles(0, math.pi, 0) * root.CFrame:ToObjectSpace(victim:GetPivot()))
	victim.Parent = film.world
	local animator = victim:FindFirstChildWhichIsA("Animator", true)
	if animator then animator:LoadAnimation(idle):Play(0) end
	film.body, film.x = victim, 0
	return victim
end

-- Keeps the body in the middle of the card, wherever the shot sends it.
function ShopDeaths.step(film: Film, dt: number)
	local hips = film.body and film.body:FindFirstChild("LowerTorso")
	if hips == nil or math.abs(hips.Position.X - film.place.X) > LANE.X / 2 then return end -- a new death is only put in its place a frame later
	film.x += (hips.Position.X - film.place.X - film.x) * (1 - math.exp(-FOLLOW * dt))
	film.frame.CurrentCamera.CFrame = film.view + Vector3.xAxis * film.x
end

function ShopDeaths.play(film: Film)
	if film.thread then return end
	film.floor.Parent = Workspace
	local effects = (ReplicatedStorage :: any).Assets.Effects.DeathEffects
	local death = require(effects[film.name]) :: any
	film.thread = task.spawn(function()
		while true do
			local victim = newVictim(film)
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
	film.world:ClearAllChildren() -- a death without its body stops by itself
	film.floor.Parent = nil
end

return ShopDeaths
