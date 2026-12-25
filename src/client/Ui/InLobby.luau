--!strict
-- True while this player stands in the lobby: spawned, without a gun (SpawnService sets Armed), also when others are in a match.

local Players = game:GetService("Players")

return function(): boolean
	local character = Players.LocalPlayer.Character
	return character ~= nil and character:GetAttribute("Armed") == false
end
