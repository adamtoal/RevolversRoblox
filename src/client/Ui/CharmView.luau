--!strict
-- Draws a charm (ReplicatedStorage.Assets.Charms) in a ViewportFrame. A second call replaces the first.
-- tall: studs from top to bottom. hanging: the loop it hangs from is the exact middle, so turning the frame swings it; else the charm is in the middle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VIEW = 12 -- degrees: from far away, flat like the gun pictures
local TURN = CFrame.Angles(0, math.rad(-14), 0) -- a little from the side

return function(viewport: any, id: string?, tall: number, hanging: boolean, kills: number?)
	viewport:ClearAllChildren()
	local meshes = (ReplicatedStorage :: any).Assets:FindFirstChild("Charms")
	local mesh = id and meshes and meshes:FindFirstChild(id)
	if mesh == nil then return end
	local charm = mesh:Clone()
	charm.Anchored = true
	charm:PivotTo(if id == "Bracket" then CFrame.Angles(0, math.pi / 2, 0) else TURN)
	local middle = if hanging then Vector3.zero else Vector3.new(0, charm.Position.Y, 0)
	local camera = Instance.new("Camera")
	camera.FieldOfView = VIEW
	camera.CFrame = CFrame.new(middle + Vector3.new(0, 0, tall / 2 / math.tan(math.rad(VIEW / 2))))
	local plate = charm:FindFirstChild("Plate")
	if plate then -- a ViewportFrame doesn't draw the number on it: write it over the picture
		local number = plate.Gui.Kills:Clone()
		local wide = tall * viewport.AbsoluteSize.X / math.max(viewport.AbsoluteSize.Y, 1)
		local at = plate.Position - middle
		number.AnchorPoint = Vector2.new(0.5, 0.5)
		number.Position = UDim2.fromScale(0.5 + at.X / wide, 0.5 - at.Y / tall)
		number.Size = UDim2.fromScale(plate.Size.X * 0.94 / wide, plate.Size.Y * 0.9 / tall)
		number.Text = tostring(kills or 0)
		number.Parent = viewport
		plate:Destroy()
	end
	charm.Parent, camera.Parent = viewport, viewport
	viewport.CurrentCamera = camera
end
