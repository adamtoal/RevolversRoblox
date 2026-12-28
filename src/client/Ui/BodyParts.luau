--!strict
-- The BaseParts and Decals in a character, remembered, so hiding a body every frame doesn't search through it every frame.

type Parts = { parts: { BasePart }, decals: { Decal } }

local known: { [Model]: Parts | false } = {} -- false: something was added or removed, look again

return function(character: Model): Parts
	local found = known[character]
	if found then return found end
	if found == nil then
		local function changed() if known[character] then known[character] = false end end
		character.DescendantAdded:Connect(changed)
		character.DescendantRemoving:Connect(changed)
		character.Destroying:Once(function() known[character] = nil end)
		character.AncestryChanged:Connect(function() if character.Parent == nil then known[character] = nil end end)
	end
	local list: Parts = { parts = {}, decals = {} }
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then table.insert(list.parts, d) elseif d:IsA("Decal") then table.insert(list.decals, d) end
	end
	known[character] = list
	return list
end
