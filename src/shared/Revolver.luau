--!strict
-- Finding the revolver on a character (attached by RevolverService, see docs/ASSETS.md).

local Revolver = {}

-- The barrel's tip: where shots start, on the server and the client.
function Revolver.muzzle(character: Model?): Attachment?
	local revolver = character and character:FindFirstChild("Revolver")
	local frame = revolver and revolver:FindFirstChild("Frame")
	return frame and frame:FindFirstChild("Muzzle") :: Attachment?
end

return Revolver
