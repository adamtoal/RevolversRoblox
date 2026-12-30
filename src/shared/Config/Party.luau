--!strict
-- Parties: friends who always play on the same team (Server/Services/PartyService, Client/Controllers/PartyController).

return table.freeze({
	Size = 4, -- at most; never more than fit on one team (Match.MaxPlayers / 2)
	AskTime = 15, -- seconds to answer an invite
	AskAgain = 10, -- seconds before the same player can invite the same one again, after a no or no answer
	RequestGap = 0.1, -- seconds between one player's requests (server rate limit)
	BotAnswers = table.freeze({ 3, 7 }), -- seconds after which a bot says no
	InviteLinkTries = 10, -- seconds to wait for Roblox to say who invited someone who has just joined
})
