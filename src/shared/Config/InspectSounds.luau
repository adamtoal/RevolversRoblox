--!strict
-- The whoosh of the gun going round while it is inspected (Client/Controllers/InspectSoundController). When each one comes: Whoosh in Config/Animations.
-- Five recordings the user picked by ear (2026-12-30): one per inspect, never the same twice in a row.

return table.freeze({
	-- Pro Sound Effects, licensed on Roblox. From, To: the part that is played. Loudest: where in the recording it swishes past. Peak = how loud it is, measured, so all come out alike.
	Clips = {
		{ Id = 9125495923, From = 0, To = 0.32, Loudest = 0.075, Peak = 0.154 }, -- a bamboo stick
		{ Id = 9113942508, From = 0, To = 0.32, Loudest = 0.125, Peak = 0.143 }, -- a thin cord
		{ Id = 9126284537, From = 0.1, To = 0.45, Loudest = 0.275, Peak = 0.144 }, -- a wooden ruler
		{ Id = 9120705229, From = 0, To = 0.6, Loudest = 0.325, Peak = 0.179 }, -- soft air
		{ Id = 9119227601, From = 0, To = 0.5, Loudest = 0.2, Peak = 0.279 }, -- heavy, slow air
	},
	Vary = 0.05, -- how much the pitch changes from turn to turn, either way
	Own = 0.09,
	Others = 0.07, -- right next to them
	Near = 6, -- studs: full loudness up to here
	Far = 35, -- silent from here
})
