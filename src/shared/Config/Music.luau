--!strict
-- The music, by where it plays. Volume is before the player's own Music slider (Config/Settings).

local Music = {
	FadeIn = 3, -- seconds
	FadeOut = 1.5,
	Tracks = {
		Match = { Id = 112208739082065, Volume = 0.25 }, -- "Saloon Lights Are Dancing"; quiet, so shots and steps stay clear
		Lobby = { Id = 120368159245492, Volume = 0.35 }, -- "Saloon Piano Nights"
	} :: { [string]: { Id: number, Volume: number } },
}

return Music
