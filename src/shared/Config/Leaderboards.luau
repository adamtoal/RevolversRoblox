--!strict
-- The stage in the saloon: Server/Services/LeaderboardService keeps the lists, LeaderboardController draws them on Workspace.Lobby.Leaderboards.

return table.freeze({
	-- One model in Workspace.Lobby.Leaderboards per list. Side: which colour of their outfit the best player wears (Shared/Outfits).
	Boards = table.freeze({
		{ Id = "Kills", Store = "TopKills", Side = "Cowboy", Pose = 1 },
		{ Id = "Wins", Store = "TopWins", Side = "Sheriff", Pose = 2 },
	}),
	Rows = 7, -- on a board, above your own
	Ranked = 100, -- this many places are known (one page of an OrderedDataStore, 100 at most); further down your own place says "100+"

	Refresh = 120, -- seconds a list stays as it is. One server makes it for all of them
	Check = 30, -- seconds between looking whether another server made a new one
	SaveEvery = 180, -- seconds between saving the scores of who is playing; also when they join and leave
	Shared = "Leaderboards", -- the MemoryStore map the servers share the lists in
	KeepFor = 3600, -- seconds it stays there when nobody makes a new one

	InsteadOfSecret = "Supernova", -- the gun in the hand of a best player who has a Secret one equipped

	-- Small pictures of the outfits, in one image of 4 by 3 (Assets/Renders/leaderboards/faces.html).
	FaceImage = "rbxassetid://118544695792216",
	FaceSize = 256,
	FaceColumns = 4,
	Faces = table.freeze({ "Default", "Prospector", "Engineer", "BountyHunter", "Bandit", "RodeoStar", "Vaquero", "BoneRider", "StarRider", "RanchHand", "Trapper", "GrandMarshal" }),

	-- How the best players stand, for Ui/WinnerRig: RS, RE, RH right shoulder, elbow and hand, LS, LE, LH left, RL, LL legs, RA, LA ankles, N neck.
	-- Right arm: y above 0 is away from the body; left arm: below 0.
	Poses = table.freeze({
		{ -- a hand on the hip, the gun low
			LS = Vector3.new(14, -38, 0), LE = Vector3.new(-28, 88, 0), RS = Vector3.new(4, 12, 0), RE = Vector3.new(-30, -6, 0), RH = Vector3.new(0, 0, -60),
			LL = Vector3.new(0, -5, 0), RL = Vector3.new(0, 5, 0), LA = Vector3.new(0, 5, 0), RA = Vector3.new(0, -5, 0), N = Vector3.new(0, 0, -5),
		},
		{ -- the gun across the chest
			LS = Vector3.new(14, -38, 0), LE = Vector3.new(-28, 88, 0), RS = Vector3.new(-4, 14, 0), RE = Vector3.new(-106, 0, 58), RH = Vector3.new(0, 0, -90),
			LL = Vector3.new(0, -5, 0), RL = Vector3.new(0, 5, 0), LA = Vector3.new(0, 5, 0), RA = Vector3.new(0, -5, 0), N = Vector3.new(0, 0, 6),
		},
	}),
})
