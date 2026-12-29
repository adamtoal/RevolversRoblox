--!strict
-- Gun mastery: the charms every gun earns by its own kills, first to last (Server/Services/MasteryService, Shared/Mastery).
-- Id is a mesh in ReplicatedStorage.Assets.Charms. Only looks: a charm never changes how a gun shoots.

return table.freeze({
	List = table.freeze({
		table.freeze({ Id = "Bullet", Name = "Bullet", Kills = 25 }),
		table.freeze({ Id = "Horseshoe", Name = "Horseshoe", Kills = 75 }),
		table.freeze({ Id = "Boot", Name = "Boot", Kills = 150 }),
		table.freeze({ Id = "Skull", Name = "Longhorn skull", Kills = 300 }),
		table.freeze({ Id = "Badge", Name = "Kill badge", Kills = 500 }), -- shows the gun's real kills
	}),

	-- Where the bracket sits under the front of the gun, from its Frame (the same on every gun).
	Mount = CFrame.new(0, 0.01635, -0.61542),
	Yaw = 115, -- degrees the charm is turned from facing the shooter: seen from the side and by whoever they aim at
	FirstPersonYaw = -22, -- in your own hand it faces you
	FirstPersonScale = 0.8, -- and hangs a little smaller and further left, so the hand doesn't cover it
	FirstPersonShift = CFrame.new(-0.06, 0, 0),

	-- How it swings (Client/Ui/CharmSwing).
	Length = 0.4, -- studs from the loop to the middle of the charm
	Pull = 130, -- back to hanging straight down
	Damping = 8, -- how soon it comes to rest
	Drag = 0.4, -- share of the gun's own movement that swings it
	Smoothing = 4, -- how fast it feels that movement; lower is softer, and hides small jerks
	MaxPush = 60, -- how hard it can be pushed at most (a respawn, a flick of the camera)
	MaxAngle = 62, -- degrees from the gun's own down, so it never goes through the gun
	Far = 90, -- studs from the camera; past it, it just hangs
})
