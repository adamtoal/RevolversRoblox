--!strict
-- Saving and equipping (Server/Services/PlayerDataService, Server/Services/LoadoutService).

return table.freeze({
	StoreName = "PlayerData",
	GiftStoreName = "Gifts", -- what was given to each player and not picked up yet (GiftService). Studio has one of its own
	TradeStoreName = "Trades", -- one short-lived record per trade (Server/TradeGuns)
	-- Key = KeyPrefix .. UserId, the pattern Roblox's right-to-be-forgotten deletion can match
	-- (register "User_{UserId}" in Creator Hub > Data Stores Manager > RTBF Deletion).
	KeyPrefix = "User_",
	Version = 1, -- of the saved data; bump with a migration in PlayerDataService when its shape changes

	LoadAttempts = 5, -- tries before playing on defaults without saving
	SaveAttempts = 4,
	RetryDelay = 1, -- seconds before the first retry; doubles each time
	MaxRetryDelay = 8, -- seconds
	AutosaveInterval = 60, -- seconds; also renews this server's claim on the data
	LockTimeout = 180, -- seconds; a claim not renewed for this long belongs to a server that died
	ShutdownWait = 25, -- seconds the server waits for the final saves when it shuts down

	EquipCooldown = 0.25, -- seconds between one player's Equip requests (server rate limit)
	MaxItemNameLength = 50, -- longer item names are refused without a lookup

	-- What a player wears without a saved choice, or when a saved item no longer exists.
	DefaultEquipped = table.freeze({
		Revolvers = "Base",
		Eliminations = "Dramatic",
		Characters = "Default",
	}),
})
