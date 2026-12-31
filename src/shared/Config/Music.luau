--!strict
-- The music, by where it plays. Songs take turns; add a line to add a song.
-- Volume is before the player's own Music slider (Config/Settings), per song because recordings differ in loudness.

local Music = {
	FadeIn = 3, -- seconds
	FadeOut = 1.5,
	Tracks = {
		Match = { -- quiet, so shots and steps stay clear
			{ Id = 112208739082065, Volume = 0.116 }, -- "Saloon Lights Are Dancing"
			{ Id = 116862997264860, Volume = 0.116 }, -- "Frontier Sunset"
		},
		Lobby = {
			{ Id = 120368159245492, Volume = 0.162 }, -- "Saloon Piano Nights"
			{ Id = 117989631067290, Volume = 0.116 }, -- "Saddlebag Dreams"; a louder recording
		},
	} :: { [string]: { { Id: number, Volume: number } } },
}

return Music
