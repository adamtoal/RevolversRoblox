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

-- Server only.
function Owned.set(player: Player, tab: string, itemName: string, owned: boolean)
	local folder = player:FindFirstChild("Owned") or Instance.new("Folder")
	folder.Name, folder.Parent = "Owned", player
	local name = `{tab}_{itemName}`
	local value = (folder:FindFirstChild(name) or Instance.new("BoolValue")) :: BoolValue
	value.Name, value.Value, value.Parent = name, owned, folder
end

return Owned
