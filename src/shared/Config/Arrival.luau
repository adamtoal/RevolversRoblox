--!strict
-- Everyone plays in a server of their own, with bots and friends (Server/Services/ArrivalService).

return table.freeze({
	InviteWait = 3, -- seconds after joining that Roblox may take to say who invited someone, before they are taken for a stranger
	LateInvite = 10, -- the same for someone who is alone in their server, and doesn't wait for it
	FriendTries = 3, -- to ask Roblox whether two players are friends
	Tries = 5, -- to get someone to their own server
	RetryDelay = 3, -- seconds between them
	LeaveWait = 25, -- seconds a move may take before it counts as failed
	StoreName = "OwnServers",
	StoreFor = 150, -- seconds a server can be found after it last said a player is there
	StoreEvery = 60, -- seconds between saying so
})
