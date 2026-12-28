--!strict
-- Could something at this point be on the screen? Generous on purpose: `margin` studs around the edges, or that close to the
-- camera, still count. For skipping visual work nobody can see.

return function(camera: Camera, at: Vector3, margin: number): boolean
	local seen = camera.CFrame:PointToObjectSpace(at)
	if seen.Magnitude < margin then return true end
	local up = math.tan(math.rad(camera.FieldOfView) / 2)
	local side = up * camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	return seen.Z < 0 and math.abs(seen.X) < margin - seen.Z * side and math.abs(seen.Y) < margin - seen.Z * up
end
