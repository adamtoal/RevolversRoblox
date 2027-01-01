--!strict
-- Gifts bought in the shop for someone else (Server/Services/GiftService, client GiftController). What can be given: everything in
-- Config/Shop that costs Robux itself (outfits, deaths, packs of Stars). Never cases, passes, or anything priced in Stars (user, 2026-12-31).

return table.freeze({
	-- Saved by number: only add at the end, never change the order.
	Notes = table.freeze({ "Surprise!", "Happy birthday!", "Good game, partner!", "Thanks for the help!", "You earned it!", "Enjoy!" }) :: { string },
	Cooldown = 0.7, -- seconds between one player's requests (server rate limit)
	Remember = 60, -- seconds the server remembers who already has what, and a player's name
	PaidWait = 600, -- seconds a gift that was paid for may wait for Roblox's receipt; until then the same thing can't be bought again
	LeftOver = 120, -- seconds after joining in which receipts of the last visit still arrive; after that an unpaid gift is forgotten
	StarsPerRobux = 16, -- for an outfit or a death someone got twice: Stars instead, at the rate of Config/Shop.Stars
	History = 200, -- delivered gifts remembered per player, so none is given twice
	Friends = 200, -- friends looked up for the list
	Rows = 60, -- people shown at once
	Later = 60, -- seconds until an unopened gift comes back after it was put away
})
