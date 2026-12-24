--!strict
-- Every RemoteEvent in the game is named here. The server creates them; the client waits for them.
-- Add a name to NAMES when a system needs one. Remotes.get errors on a name that isn't listed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES: { string } = {
	"ShotFired", -- server -> all clients: (shooter, hitPosition, hitNormal?, hitPart?) for shot effects
	"Eliminated", -- server -> all clients: (killer, victim, deathName) deathName = the killer's equipped death (DeathController)
	"ShotReport", -- client -> server: (data) when your shot fired, your gun position and where you saw others. Checked by ShotService; never names a hit.
	"HitDebugReport", -- client -> server, developer-only diagnostics (Config/HitDebug): (kind, data). Never affects outcomes.
	"HitDebugLog", -- server -> one client, developer-only: (line) a diagnostics line to print in the tester's own Output.
	"MapVote", -- client -> server: (mapName) a vote for one of the maps offered in ReplicatedStorage.Round (MapService).
	"Equip", -- client -> server: (tab, itemName) tab "Revolvers" or "Eliminations"; checked by LoadoutService. Answered through the player attributes EquippedRevolvers / EquippedEliminations.
	"OpenCase", -- client -> server, developers only for now: (caseId, method, requestId) method "Stars" or "Robux"; checked by CaseService.
	"CaseOpened", -- server -> one client: (requestId, opening?, problem?) the saved result of OpenCase, or why there is none.
	"ResetCases", -- client -> server, developers only: () forget every skin won from cases, to test again.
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
