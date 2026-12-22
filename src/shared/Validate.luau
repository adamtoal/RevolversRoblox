--!strict
-- Checks for values that come from clients. Clients control their input, so never trust it.

local Validate = {}

-- A real, roughly unit-length direction: rejects nil, NaN, zero, infinity and huge values.
function Validate.direction(v: any): boolean
	if typeof(v) ~= "Vector3" then return false end
	local m = (v :: Vector3).Magnitude
	return m == m and m > 0.9 and m < 1.1 -- m == m is false for NaN
end

return Validate
