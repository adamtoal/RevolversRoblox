--!strict
-- Draws someone's whole character, standing and breathing, in a ViewportFrame. Always with room round it: nothing is ever cut off.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Outfits = require(Shared:WaitForChild("Outfits") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)

local FIELD_OF_VIEW = 20
local FROM = Vector3.new(0.28, 0.1, -1).Unit -- where the camera stands, from the character
local ROOM_X, ROOM_Y = 1.17, 1.12 -- times the size of the character

return function(view: ViewportFrame, who: Participants.Participant)
	view:ClearAllChildren()
	local body = Participants.character(who)
	local side = body and body:GetAttribute("Side")
	local template = Outfits.model(who:GetAttribute("EquippedCharacters"), if type(side) == "string" then side else "Cowboy")
	local idle = Instance.new("Animation")
	idle.AnimationId = (template :: any).Animate.idle:FindFirstChildOfClass("Animation").AnimationId

	local copy = template:Clone()
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	copy:PivotTo(CFrame.identity)
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			if d.Transparency >= 1 then continue end
			local x, y, z = d.CFrame.XVector:Abs() * d.Size.X, d.CFrame.YVector:Abs() * d.Size.Y, d.CFrame.ZVector:Abs() * d.Size.Z
			local half = (x + y + z) / 2
			low, high = low:Min(d.Position - half), high:Max(d.Position + half)
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	local world = Instance.new("WorldModel")
	copy.Parent = world
	world.Parent = view
	local animator = copy:FindFirstChildWhichIsA("Animator", true)
	if animator then animator:LoadAnimation(idle):Play(0) end

	local middle, size = (low + high) / 2, high - low
	local aspect = view.AbsoluteSize.X / math.max(view.AbsoluteSize.Y, 1)
	local need = math.max(size.Y * ROOM_Y, size.X * ROOM_X / aspect)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(middle + FROM * (need / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2)) + size.Z / 2), middle)
	camera.Parent = view
	view.CurrentCamera = camera
end
