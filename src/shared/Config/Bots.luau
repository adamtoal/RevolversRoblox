--!strict
-- Bots (Server/Services/BotService). They fill a casual match; never a ranked one.

return table.freeze({
	-- Developers only (the same people as Config/HitDebug): the Bots buttons in Studio's test panel, the SetBots remote.
	DevControls = true,
	SetCooldown = 0.25, -- seconds between one developer's requests
})
