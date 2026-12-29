--!strict
-- Codes players type in the Settings menu (CodeService). The codes themselves are NOT here: this repo is public and players can read
-- shared modules. They are in the game's live configs (Creator Dashboard > Configs), key ConfigKey, a JSON value; docs/CODES.md says how.

return {
	ConfigKey = "Codes",
	MaxLength = 30, -- letters of a code
	Cooldown = 1, -- seconds between two tries of one player
}
