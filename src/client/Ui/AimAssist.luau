--!strict
-- Aim assist for fingers (Config/Touch.Assist). Near an enemy in plain sight looking is slower and bends towards them, the view goes along
-- with their movement, and a shot that just misses goes to them. The server still decides what a shot hits (ShotService).
-- It only ever helps a finger that is aiming: your own walking never turns the camera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assist = require(Shared:WaitForChild("Config"):WaitForChild("Touch") :: ModuleScript).Assist
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)

local SmoothMotionController = require((script.Parent :: any).Parent:WaitForChild("Controllers"):WaitForChild("SmoothMotionController") :: ModuleScript)

local AIM_AT = { "UpperTorso", "Head", "LowerTorso" }

local AimAssist = {}

local target: Model? = nil
local lastPosition: Vector3? = nil -- of the target, one frame ago
local strength = 0 -- 0 to 1: the help eases in and out, so it never grabs the view
local owed = Vector2.zero -- of an enemy's movement: what the view still has to glide along
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function angle(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
end

local function inSight(from: Vector3, point: Vector3, character: Model): boolean
	local hit = Workspace:Raycast(from, point - from, params)
	return hit == nil or hit.Instance:IsDescendantOf(character)
end

-- The part of an enemy closest to where you look, and how many degrees off it is.
local function nearest(character: Model, from: Vector3, look: Vector3): (Vector3?, number)
	local best, closest = nil, math.huge
	for _, name in AIM_AT do
		local part = character:FindFirstChild(name) :: BasePart?
		if part == nil then continue end
		local off = angle((part.Position - from).Unit, look)
		if off < closest then best, closest = part.Position, off end
	end
	return best, closest
end

-- How many degrees something this many studs wide is, at this distance.
local function width(studs: number, distance: number): number
	return math.deg(math.atan(studs / math.max(distance, 1)))
end

-- The enemy closest to the crosshair, if near enough, the spot on them it is closest to, and how close: 1 = right on it, 0 = at the edge.
local function find(view: CFrame): (Model?, Vector3?, number)
	local me = Players.LocalPlayer
	params.FilterDescendantsInstances = { me.Character :: any }
	local best, at, closest, share = nil, nil, math.huge, 0
	for _, who in Participants.all() do
		if not Participants.enemies(me, who) then continue end
		local character = Participants.character(who)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character == nil or humanoid == nil or humanoid.Health <= 0 or character:FindFirstChildOfClass("ForceField") then continue end
		local spot, off = nearest(character, view.Position, view.LookVector)
		if spot == nil or off >= closest then continue end
		local distance = (spot - view.Position).Magnitude
		local reach = width(Assist.Body, distance) + Assist.Around
		if distance < Assist.Range and off < reach and inSight(view.Position, spot, character) then
			best, at, closest, share = character, spot, off, 1 - off / reach
		end
	end
	return best, at, share * share * (3 - 2 * share)
end

local function angles(way: Vector3): (number, number)
	local unit = way.Unit
	return math.atan2(-unit.X, -unit.Z), math.asin(unit.Y)
end

local function turnBetween(from: Vector3, to: Vector3): Vector2
	local fromYaw, fromPitch = angles(from)
	local toYaw, toPitch = angles(to)
	return Vector2.new((toYaw - fromYaw + math.pi) % (2 * math.pi) - math.pi, toPitch - fromPitch)
end

-- How far the view turns this frame, in radians (left, up), for a finger that asks for `wanted`. `aiming`: a finger is down to look around.
function AimAssist.turn(view: CFrame, wanted: Vector2, aiming: boolean, dt: number): Vector2
	local character, spot, close = find(view)
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart? -- not a part that bobs along with the animation
	local now = root and SmoothMotionController.drawn(root).Position
	local before = if character == target then lastPosition else nil
	target, lastPosition = character, now
	if not aiming then
		strength, owed = 0, Vector2.zero
		return wanted
	end
	strength += (close - strength) * (1 - math.exp(-3 * dt / (if close > strength then Assist.EaseIn else Assist.EaseOut)))
	local turn = wanted * (1 - (1 - Assist.Slow) * strength)
	local off = if spot then turnBetween(view.LookVector, spot - view.Position) else Vector2.zero
	-- Only a finger that goes their way is pulled along, so you never get stuck on someone.
	if off.Magnitude > 1e-4 then turn += off.Unit * math.clamp(wanted:Dot(off.Unit) * Assist.Pull * strength, 0, off.Magnitude * math.min(Assist.PullEase * dt, 1)) end
	-- Both seen from where you are now: only what the enemy moved counts, not what you walked.
	if before and now then owed += turnBetween(before - view.Position, now - view.Position) * Assist.Follow * strength end
	local glide = owed * (1 - math.exp(-3 * dt / Assist.Glide))
	owed -= glide
	return turn + glide
end

-- Where a shot along `ray` goes instead, if it would only just miss the enemy under the crosshair.
function AimAssist.bend(ray: Ray): Vector3?
	local character = target
	if character == nil or character.Parent == nil then return nil end
	local spot, off = nearest(character, ray.Origin, ray.Direction)
	if spot == nil or off > width(Assist.BendBody, (spot - ray.Origin).Magnitude) + Assist.BendAround or not inSight(ray.Origin, spot, character) then return nil end
	return spot
end

function AimAssist.stop()
	target, lastPosition, strength, owed = nil, nil, 0, Vector2.zero
end

return AimAssist
