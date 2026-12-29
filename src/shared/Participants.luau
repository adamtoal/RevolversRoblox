--!strict
-- Everyone in a match: real players and bots, handled the same way by rounds, spawning, shots and the screens.
-- A participant is a Player, or for a bot its record: a Folder in ReplicatedStorage.Bots (BotService makes them) with the
-- attributes a Player would have (DisplayName, Team, EquippedRevolvers, RoundKills...) and an ObjectValue `Character`.
-- Bots are never Players and have no user ID, so anything that saves or pays loops over Players and never sees them.
-- Works on the server and on clients. Safe inside the simulation: nothing here yields after loading.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Teams = game:GetService("Teams")

local Round = require(script.Parent:WaitForChild("Round") :: ModuleScript)

local FOLDER_NAME = "Bots"

local folder: Instance
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

export type Participant = any -- Player | Folder

local Participants = { folder = folder, BODIES = "Characters" } -- BODIES: collision group of every character (SpawnService)

function Participants.isBot(who: Participant): boolean
	return not who:IsA("Player")
end

function Participants.bots(): { Participant }
	return folder:GetChildren()
end

function Participants.all(): { Participant }
	local list: { Participant }, bots = Players:GetPlayers(), folder:GetChildren()
	return table.move(bots, 1, #bots, #list + 1, list)
end

-- Tells participants apart in keys. A bot's never looks like a user ID.
function Participants.id(who: Participant): string
	return if Participants.isBot(who) then who.Name else tostring(who.UserId)
end

function Participants.displayName(who: Participant): string
	return if Participants.isBot(who) then who:GetAttribute("DisplayName") or who.Name else who.DisplayName
end

-- "Cowboys", "Sheriffs", or nil for someone who isn't in the match.
function Participants.team(who: Participant): string?
	if Participants.isBot(who) then return who:GetAttribute("Team") end
	return who.Team and who.Team.Name
end

-- Whether these two fight each other. Nobody without a team is in the match.
function Participants.enemies(a: Participant, b: Participant): boolean
	local own, other = Participants.team(a), Participants.team(b)
	return a ~= b and own ~= nil and other ~= nil and (own ~= other or Round.mode() == "FreeForAll")
end

-- The team whose colours someone is shown in: their own, or for everyone in Free-for-All the red of the Cowboys.
function Participants.colors(who: Participant): string?
	local team = Participants.team(who)
	return if team and Round.mode() == "FreeForAll" then "Cowboys" else team
end

function Participants.setTeam(who: Participant, name: string)
	if Participants.isBot(who) then
		who:SetAttribute("Team", name)
	else
		who.Team = Teams:FindFirstChild(name)
	end
end

function Participants.teamChanged(who: Participant): RBXScriptSignal
	return if Participants.isBot(who) then who:GetAttributeChangedSignal("Team") else who:GetPropertyChangedSignal("Team")
end

function Participants.character(who: Participant): Model?
	if not Participants.isBot(who) then return who.Character end
	local value = who:FindFirstChild("Character")
	return value and value.Value
end

function Participants.setCharacter(who: Participant, character: Model)
	if Participants.isBot(who) then who.Character.Value = character else who.Character = character end
end

-- Fires with the new character.
function Participants.characterAdded(who: Participant): RBXScriptSignal
	return if Participants.isBot(who) then who.Character.Changed else who.CharacterAdded
end

function Participants.fromCharacter(character: Model): Participant?
	local player = Players:GetPlayerFromCharacter(character)
	if player then return player end
	for _, bot in folder:GetChildren() do
		if Participants.character(bot) == character then return bot end
	end
	return nil
end

-- Calls back for everyone here now and everyone who comes later.
function Participants.onAdded(callback: (Participant) -> ())
	Players.PlayerAdded:Connect(callback)
	folder.ChildAdded:Connect(callback)
	for _, who in Participants.all() do
		task.spawn(callback, who)
	end
end

function Participants.onRemoved(callback: (Participant) -> ())
	Players.PlayerRemoving:Connect(callback)
	folder.ChildRemoved:Connect(callback)
end

return Participants
