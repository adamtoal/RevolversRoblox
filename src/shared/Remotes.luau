--!strict
-- Every RemoteEvent in the game is named here. The server creates them; the client waits for them.
-- Add a name to NAMES when a system needs one. Remotes.get errors on a name that isn't listed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES: { string } = {
	"ShotFired", -- server -> all clients: (shooter, hitPosition, hitNormal?, hitPart?) for shot effects
	"Eliminated", -- server -> all clients: (killer, victim)
}

local folder: Folder
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

local Remotes = {}

function Remotes.get(name: string): RemoteEvent
	assert(table.find(NAMES, name), `Unknown remote "{name}": add it to NAMES in Remotes.luau`)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
