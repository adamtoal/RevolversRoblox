--!strict
-- Finding the revolver on a character (attached by RevolverService, see docs/ASSETS.md) and where its
-- shots go. Used by the server (ShotService, which decides hits) and the client (matching visuals).

local Workspace = game:GetService("Workspace")

local Revolver = {}

-- The barrel's tip: where shots start.
function Revolver.muzzle(character: Model?): Attachment?
	local revolver = character and character:FindFirstChild("Revolver")
	local frame = revolver and revolver:FindFirstChild("Frame")
	return frame and frame:FindFirstChild("Muzzle") :: Attachment?
end

-- Casts a shot: from the muzzle along `direction`, up to `range`. If the gun is clipping into something
-- (a wall or corner between the body and the muzzle), the shot hits that surface instead.
-- `params` must already exclude the shooter. Third result: true if the gun was clipping into something.
function Revolver.cast(character: Model, direction: Vector3, range: number, params: RaycastParams): (Vector3?, RaycastResult?, boolean)
	local muzzle = Revolver.muzzle(character)
	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	if muzzle == nil or torso == nil then return nil, nil, false end
	local origin = muzzle.WorldPosition

	local clipped = Workspace:Raycast(torso.Position, origin - torso.Position, params)
	if clipped then
		return clipped.Position, clipped, true
	end
	local result = Workspace:Raycast(origin, direction * range, params)
	return if result then result.Position else origin + direction * range, result, false
end

return Revolver
