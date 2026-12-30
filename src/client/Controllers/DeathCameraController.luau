--!strict
-- The camera while you're dead (UI: adamtoal): it turns down to your body and floats up above it until you respawn,
-- while the colours drain and a thump sinks. Only you hear it (StarterGui.KillEffects.Death).
-- Runs on top of CameraController. Client only: it decides nothing.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local QuietShots = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("QuietShots") :: ModuleScript) :: any
local vary = require((script.Parent :: any).Parent:WaitForChild("Ui"):WaitForChild("Vary") :: ModuleScript) :: any

local TURN_TIME = 1.1 -- seconds to turn down to the body and move over it
local LOW, HIGH = 5, 15 -- studs above the body where the float starts and where it ends up
local FLOAT = 1.5 -- seconds; higher = a slower float
local BACK = 4 -- studs it stays behind the body, so it never looks straight down
local FOLLOW = 7 -- how tightly it follows the body; higher = tighter
local NEAR = 40 -- studs; the copy starts out at the world's centre for one frame, which is ignored
local NO_COPY = 0.25 -- seconds without a copy before the real body is shown
local WALL_ROOM = 0.6 -- radius kept free around the camera
local GIVE = 4 -- how fast it gives way to a wall or roof; higher = faster
local DRAINED = -0.45 -- colour saturation while dead

local DeathCameraController = {}

local player = Players.LocalPlayer
local rays = RaycastParams.new()
rays.FilterType, rays.RespectCanCollide = Enum.RaycastFilterType.Exclude, true

local dead: Model? -- the character that died; nil while alive
local body: Model? -- the copy DeathEffects animates
local since, back, roof = 0, 0, 0 -- back, roof: free studs behind and above the body
local from, focus = CFrame.identity, Vector3.zero
local drain: ColorCorrectionEffect
local scoreboard: any, crosshair: any, thump: Sound
local thumpSpeed = 1 -- as set on the Sound in Studio

local function chest(model: Model): Vector3?
	local part = (model:FindFirstChild("Watch") or model:FindFirstChild("UpperTorso")) :: BasePart? -- Watch: a death whose body leaves (Smoking Boots)
	return part and part.Position
end

local function room(start: Vector3, direction: Vector3, wanted: number): number
	local hit = Workspace:Spherecast(start, WALL_ROOM, direction * wanted, rays)
	return if hit then hit.Distance else wanted
end

local function die(character: Model, camera: Camera)
	dead, body, since, back, roof = character, nil, 0, BACK, HIGH
	from, focus = camera.CFrame, chest(character) or camera.Focus.Position
	local ignore: { Instance } = {}
	for _, other in Participants.all() do
		local model = Participants.character(other)
		if model then table.insert(ignore, model) end
	end
	rays.FilterDescendantsInstances = ignore
	thump.PlaybackSpeed = thumpSpeed * vary()
	thump:Play()
	QuietShots(1)
end

local function revive()
	dead, body = nil, nil
	drain.Enabled = false
	if crosshair then crosshair.Visible = true end
end

local function findBody(): Model?
	for _, item in Workspace:GetChildren() do
		if item:GetAttribute("DeathOf") == player.UserId then
			rays:AddToFilter(item) -- its own body must not count as a wall
			return item :: Model
		end
	end
	return nil
end

local function update(deltaTime: number)
	local camera, character = Workspace.CurrentCamera, player.Character
	if dead and character ~= dead then revive() end
	if camera == nil or character == nil then return end
	if dead == nil then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid == nil or humanoid.Health > 0 then return end
		die(character, camera)
	end
	since += deltaTime

	body = body or findBody()
	local at = body and body.Parent and chest(body)
	if at and (at - focus).Magnitude < NEAR then focus = focus:Lerp(at, 1 - math.exp(-FOLLOW * deltaTime)) end

	-- No killer (a reset or a fall) means no animated copy, and first person had hidden the real body.
	if body == nil and since > NO_COPY then
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") then part.LocalTransparencyModifier = 0 end
		end
	end

	local k = math.min(since / TURN_TIME, 1)
	k = k * k * (3 - 2 * k)
	local _, yaw = from:ToOrientation()
	local forward = CFrame.fromOrientation(0, yaw, 0).LookVector

	-- A clear spot above the body, under any roof. Changes ease in, so the camera glides and never snaps.
	local give = 1 - math.exp(-GIVE * deltaTime)
	back += (room(focus, -forward, BACK) - back) * give
	roof += (room(focus - forward * back, Vector3.yAxis, HIGH) - roof) * give
	local height = math.min(LOW + (HIGH - LOW) * (1 - math.exp(-since / FLOAT)), roof)
	local position = from.Position:Lerp(focus - forward * back + Vector3.yAxis * height, k)

	-- The direction stays the one you were looking in; only the tilt changes.
	local down = focus - position
	local tilt = CFrame.fromOrientation(math.atan2(down.Y, math.max(down:Dot(forward), 0.5)), yaw, 0)
	camera.CFrame = CFrame.new(position) * from.Rotation:Lerp(tilt, k)
	camera.Focus = CFrame.new(focus)

	-- The Loadout menu and the winner screen hide the scoreboard; they keep their own colours.
	drain.Enabled = scoreboard.Enabled
	drain.Saturation = DRAINED * k
	crosshair = crosshair or (player :: any).PlayerGui.Crosshair:FindFirstChild("Crosshair")
	if crosshair then crosshair.Visible = false end
end

function DeathCameraController.start()
	local playerGui = player:WaitForChild("PlayerGui")
	scoreboard = playerGui:WaitForChild("Scoreboard")
	playerGui:WaitForChild("Crosshair")
	thump = playerGui:WaitForChild("KillEffects"):WaitForChild("Death") :: Sound
	thumpSpeed = thump.PlaybackSpeed
	drain = Instance.new("ColorCorrectionEffect")
	drain.Name, drain.Enabled = "DeathDrain", false
	drain.Parent = Lighting
	-- After CameraController (+1), before the Loadout menu (+3) and the winner screen (+6).
	RunService:BindToRenderStep("DeathCamera", Enum.RenderPriority.Camera.Value + 2, update)
end

return DeathCameraController
