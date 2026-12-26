--!strict
-- Who may use the admin menu: only the account that owns the game. Every admin remote checks this on the server.

return function(player: Player): boolean
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end
