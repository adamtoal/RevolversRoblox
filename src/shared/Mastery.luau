--!strict
-- What each of a player's guns has done, for the screens and the charms on the guns. The server (MasteryService) keeps an IntValue per gun
-- with kills in a Folder `Mastery` on the Player, with the attribute Charm for what hangs from it.
-- Not attributes of the player: Roblox drops all of those past 1024 bytes.

local Charms = require(script.Parent:WaitForChild("Config"):WaitForChild("Charms") :: ModuleScript)

local Mastery = {}

-- Kills with this gun, and the Id of its charm (nil: none). A bot has made-up kills (Bots/Identity) and no charm.
function Mastery.get(who: Instance, gun: string): (number, string?)
	local folder = who:FindFirstChild("Mastery")
	local value = folder and folder:FindFirstChild(gun) :: IntValue?
	if value == nil then return 0, nil end
	return value.Value, value:GetAttribute("Charm") :: string?
end

-- Whether that many kills have earned the charm. False for a charm that doesn't exist.
function Mastery.earned(kills: number, charm: string): boolean
	for _, entry in Charms.List do
		if entry.Id == charm then return kills >= entry.Kills end
	end
	return false
end

-- Server only.
function Mastery.set(who: Instance, gun: string, kills: number, charm: string?)
	local folder = who:FindFirstChild("Mastery") or Instance.new("Folder")
	folder.Name, folder.Parent = "Mastery", who
	local value = (folder:FindFirstChild(gun) or Instance.new("IntValue")) :: IntValue
	value.Name, value.Value = gun, kills
	value:SetAttribute("Charm", charm)
	value.Parent = folder
end

return Mastery
