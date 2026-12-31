--!strict
-- Types used on both client and server.

export type Team = "Cowboys" | "Sheriffs"

export type Mode = "TeamDeathmatch" | "FreeForAll" | "Bounty"

-- What the client sends when it fires. The server checks all of it; nothing here is trusted.
export type ShotRequest = {
	origin: Vector3,
	direction: Vector3,
}

return {}
