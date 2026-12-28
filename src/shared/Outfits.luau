--!strict
-- What a participant looks like. An outfit is a Configuration in Assets.Outfits (its name and attributes describe the Loadout card)
-- and comes in two versions in Assets.Characters, one per side: the attributes Cowboy and Sheriff name those models.
-- Someone wears the version of the side they are on, so an outfit never hides a team.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Data") :: ModuleScript)

local Outfits = {}

-- The character model of an outfit (nil or unknown = the default one) for a side: "Cowboy" or "Sheriff".
function Outfits.model(outfit: unknown, side: string): Model
	local assets = ReplicatedStorage:WaitForChild("Assets")
	local outfits, characters = assets:WaitForChild("Outfits"), assets:WaitForChild("Characters")
	local item = if type(outfit) == "string" then outfits:FindFirstChild(outfit) else nil
	local name = (item or outfits:WaitForChild(Data.DefaultEquipped.Characters)):GetAttribute(side)
	return (characters:FindFirstChild(tostring(name)) or characters:WaitForChild(side)) :: Model
end

return Outfits
