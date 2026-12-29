--!strict
-- What a player owns, for the menus. The server (LoadoutService) keeps a BoolValue per item in a Folder `Owned` on the Player and
-- raises the attribute OwnedVersion after every change. Not attributes: Roblox drops all of a player's attributes past 1024 bytes.

local Owned = {}

-- True, false, or nil while it isn't known yet.
function Owned.get(player: Player, tab: string, itemName: string): boolean?
	local folder = player:FindFirstChild("Owned")
	local value = folder and folder:FindFirstChild(`{tab}_{itemName}`)
	return if value then (value :: BoolValue).Value else nil
end

-- How many of a gun they have; more than 1 only for guns out of cases.
function Owned.copies(player: Player, itemName: string): number
	local folder = player:FindFirstChild("Owned")
	local value = folder and folder:FindFirstChild(`Revolvers_{itemName}`) :: BoolValue?
	if value == nil or not value.Value then return 0 end
	return 1 + ((value:GetAttribute("Spares") or 0) :: number)
end

-- Server only. spares: copies besides the first.
function Owned.set(player: Player, tab: string, itemName: string, owned: boolean, spares: number?)
	local folder = player:FindFirstChild("Owned") or Instance.new("Folder")
	folder.Name, folder.Parent = "Owned", player
	local name = `{tab}_{itemName}`
	local value = (folder:FindFirstChild(name) or Instance.new("BoolValue")) :: BoolValue
	value.Name, value.Value, value.Parent = name, owned, folder
	value:SetAttribute("Spares", spares)
end

return Owned
