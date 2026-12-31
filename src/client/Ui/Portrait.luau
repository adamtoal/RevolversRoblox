--!strict
-- Draws someone's whole character, standing and breathing, in a ViewportFrame; or, for small pictures, from the shoulders up,
-- still (standing around, they look away). There `view` is a CanvasGroup holding the ViewportFrame `Picture`: only that cuts the shoulders off along round corners. The hat always fits.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Outfits = require(Shared:WaitForChild("Outfits") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)

local FIELD_OF_VIEW = 20
local FROM = Vector3.new(0.28, 0.1, -1).Unit -- where the camera stands, from the character
local NECK = 0.45 -- studs under the middle of the head: what is above has to fit in a small picture
local CHEST = 1.5 -- studs under the middle of the head: where a small picture ends
local HAT_ROOM = 1.12 -- times the height or the width of what has to fit
local TRIES = 5 -- how often what did not come in is asked for again, each time waiting a little longer
local ROOM_X, ROOM_Y = 1.17, 1.12 -- times the size of the character

return function(view: any, who: Participants.Participant, small: boolean?)
	if small then view = view.Picture end
	view:ClearAllChildren()
	local body = Participants.character(who)
	local side = body and body:GetAttribute("Side")
	local template = Outfits.model(who:GetAttribute("EquippedCharacters"), if type(side) == "string" then side else "Cowboy")
	local idle = Instance.new("Animation")
	idle.AnimationId = (template :: any).Animate.idle:FindFirstChildOfClass("Animation").AnimationId

	local copy = template:Clone()
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	copy:PivotTo(CFrame.identity)
	local from = if small then (copy :: any).Head.Position.Y - NECK else -math.huge
	local seen: { Instance } = {} -- what has to be downloaded to see it
	for _, d in copy:GetDescendants() do
		if d:IsA("MeshPart") or d:IsA("Clothing") or d:IsA("Decal") then table.insert(seen, d) end
		if d:IsA("LuaSourceContainer") or d:IsA("BaseWrap") then -- wraps: only for layered clothing, and slow to work out
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			if d.Transparency >= 1 or d.Position.Y < from then continue end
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
	if animator and not small then animator:LoadAnimation(idle):Play(0) end

	local middle, size = (low + high) / 2, high - low
	local aspect = math.max(view.AbsoluteSize.X, 1) / math.max(view.AbsoluteSize.Y, 1) -- 1 while it has no size yet: at 0 the camera would stand infinitely far away
	local need = math.max(size.Y * ROOM_Y, size.X * ROOM_X / aspect)
	if small then
		local tall = high.Y - (copy :: any).Head.Position.Y + CHEST
		need = math.max(tall, size.X / aspect) * HAT_ROOM
		middle = Vector3.new(middle.X, high.Y + tall * (HAT_ROOM - 1) / 2 - need / 2, middle.Z)
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(middle + FROM * (need / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2)) + size.Z / 2), middle)
	camera.Parent = view
	view.CurrentCamera = camera
	-- Ahead of the long line of First/Downloads, and drawn afresh once it is all there. What fails is asked for again: otherwise it stays away until
	-- the next join. Still not there after that: it says so in the log, also in a player's own Roblox.
	task.spawn(function()
		for try = 1, TRIES do
			local missing: { string } = {}
			ContentProvider:PreloadAsync(seen, function(id: string, status: Enum.AssetFetchStatus)
				if status ~= Enum.AssetFetchStatus.Success then table.insert(missing, `{id} {status.Name}`) end
			end)
			if world.Parent ~= view then return end -- someone else is shown by now
			if small then
				world.Parent = nil
				world.Parent = view
			end
			if #missing == 0 then return end
			if try == TRIES then print(`[Portrait] {template.Name}: {#missing} of {#seen} missing: {table.concat(missing, ", ")}`) end
			task.wait(try)
		end
	end)
end
