--!strict
-- Phones and tablets play in a private server of their own (Server/Services/ArrivalService).

return table.freeze({
	InviteWait = 3, -- seconds after joining that Roblox may take to say who invited someone on a phone, before they go to their own server
	LateInvite = 10, -- the same for everyone else, who don't wait for it
	Tries = 5, -- to get someone to their server
	RetryDelay = 3, -- seconds between them
	LeaveWait = 25, -- seconds a move may take before it counts as failed
	StoreName = "PhoneServers",
	StoreFor = 150, -- seconds a server can be found after it last said a phone player is there
	StoreEvery = 60, -- seconds between saying so
})
