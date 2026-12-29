--!strict
-- Trading guns between two players in the saloon (Server/Services/TradeService, Client/Controllers/TradeController).

return table.freeze({
	MinLevel = 10, -- both players
	Guns = 6, -- at most, from each player; one side may be empty
	ConfirmWait = 3, -- seconds between both being Ready and the Confirm button working

	AskTime = 15, -- seconds to answer a request
	AskAgain = 20, -- seconds before the same player can be asked again by the same one, after a no or no answer
	IdleTime = 300, -- seconds without a change after which a trade is called off
	RequestGap = 0.08, -- seconds between one player's changes to a trade (server rate limit)
	SaveRetry = 5, -- seconds between tries while the DataStore doesn't answer in the middle of a trade
})
