--!strict
-- Where players spawn: the lobby, or the match map (docs/ASSETS.md).
--   Lobby: `Workspace.Lobby.Spawns` (adamtoal builds it).
--   Match map: `Workspace.Map.Spawns` (map loading comes in 3B).
-- Until those exist: the map is `Workspace.Outpost` where it stands, and with no lobby the lobby
-- falls back to the map's spawns (players there have no gun, so it still works as a lobby).
-- Spawn parts carry a `Team` attribute: a team name or "Any". Lobby spawns may also have none.

local Workspace = game:GetService("Workspace")

local MapService = {}

local function spawnsIn(container: Instance?): Instance?
	return container and container:FindFirstChild("Spawns")
end

function MapService.matchSpawns(): Instance?
	-- shortcut: Workspace.Outpost until map loading (3B) puts maps at Workspace.Map.
	return spawnsIn(Workspace:FindFirstChild("Map")) or spawnsIn(Workspace:FindFirstChild("Outpost"))
end

function MapService.lobbySpawns(): Instance?
	return spawnsIn(Workspace:FindFirstChild("Lobby")) or MapService.matchSpawns()
end

return MapService
