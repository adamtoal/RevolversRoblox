--!strict
-- Character hitboxes as plain boxes (CFrame + size) and the ray test against them.
-- Used to check shots against past positions without moving any live part.
-- The parts that count are Config/Combat.HitboxParts (docs/ASSETS.md).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript)

local HitBoxes = {}

export type Box = { name: string, cframe: CFrame, size: Vector3 }

-- The character's hitbox parts that exist, in HitboxParts order.
function HitBoxes.parts(character: Model): { BasePart }
	local parts = {}
	for _, name in Combat.HitboxParts do
		-- Body parts sit in the character; the hat is inside its Outfit model, so search the whole character.
		local part = character:FindFirstChild(name) or character:FindFirstChild(name, true)
		if part and part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	return parts
end

function HitBoxes.capture(character: Model): { Box }
	local boxes = {}
	for _, part in HitBoxes.parts(character) do
		table.insert(boxes, { name = part.Name, cframe = part.CFrame, size = part.Size })
	end
	return boxes
end

-- Distance along the ray where it enters the box, or nil. `direction` must be unit length.
function HitBoxes.rayBox(origin: Vector3, direction: Vector3, range: number, cframe: CFrame, size: Vector3): number?
	local o = cframe:PointToObjectSpace(origin)
	local d = cframe:VectorToObjectSpace(direction)
	local half = size / 2
	local tMin, tMax = 0, range
	for _, axis in { "X", "Y", "Z" } do
		local oa, da, ha = (o :: any)[axis] :: number, (d :: any)[axis] :: number, (half :: any)[axis] :: number
		if math.abs(da) < 1e-9 then
			if math.abs(oa) > ha then return nil end
		else
			local t1, t2 = (-ha - oa) / da, (ha - oa) / da
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tMin, tMax = math.max(tMin, t1), math.min(tMax, t2)
			if tMin > tMax then return nil end
		end
	end
	return tMin
end

-- Nearest box the ray enters: (distance, box) or nil. `padding` grows every box on each side.
function HitBoxes.raycast(origin: Vector3, direction: Vector3, range: number, boxes: { Box }, padding: number?): (number?, Box?)
	local grow = Vector3.one * 2 * (padding or 0)
	local best, bestBox = nil, nil
	for _, box in boxes do
		local t = HitBoxes.rayBox(origin, direction, range, box.cframe, box.size + grow)
		if t and (best == nil or t < best) then
			best, bestBox = t, box
		end
	end
	return best, bestBox
end

return HitBoxes
