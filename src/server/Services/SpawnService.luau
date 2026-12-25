--!strict
-- Teams, characters and spawning. Every player is a Cowboy or a Sheriff, never their own avatar.
-- Between matches everyone gets a team by themselves. Someone who joins while a match runs has none and waits in the
-- saloon: the `Play` remote puts them in that match, otherwise they are in the next one.
-- Roblox's auto-spawning is off; this service spawns each player once they've finished loading, and
-- again RespawnDelay seconds after they die: in the lobby (no gun) or, during a match, at the map (MapService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")
local Workspace = game:GetService("Workspace")

local Match = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local Round = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Round") :: ModuleScript)
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript)
local MapService = require(script.Parent:WaitForChild("MapService") :: ModuleScript)

-- Team name -> character model in ReplicatedStorage.Assets.Characters, and team colour.
local TEAMS = {
	Cowboys = { character = "Cowboy", color = BrickColor.new("Bright orange") },
	Sheriffs = { character = "Sheriff", color = BrickColor.new("Bright blue") },
}
-- Spawns pick randomly among this many of the safest points, so spawning isn't predictable.
local SPAWN_CHOICES = 3

local SpawnService = {}

local teams: { [string]: Team } = {}
local spawnCounts: { [Player]: number } = {} -- cleared on leave (not weak: Roblox can drop Instance keys early)
local lastPlayAt: { [Player]: number } = {} -- cleared on leave
local random = Random.new()

local function ensureTeams()
	for name, info in TEAMS do
		local team = Teams:FindFirstChild(name) :: Team?
		if team == nil then
			local newTeam = Instance.new("Team")
			newTeam.Name = name
			newTeam.Parent = Teams
			team = newTeam
		end
		assert(team)
		team.TeamColor = info.color
		team.AutoAssignable = false
		teams[name] = team
	end
end

-- Join the smaller team; a coin flip if they're even.
local function assignTeam(player: Player)
	local cowboys, sheriffs = #teams.Cowboys:GetPlayers(), #teams.Sheriffs:GetPlayers()
	if cowboys < sheriffs then
		player.Team = teams.Cowboys
	elseif sheriffs < cowboys then
		player.Team = teams.Sheriffs
	else
		player.Team = if random:NextInteger(1, 2) == 1 then teams.Cowboys else teams.Sheriffs
	end
end

-- Before a match (RoundService): a team for everyone who has loaded, and even teams after players left.
function SpawnService.fillTeams()
	for _, player in Players:GetPlayers() do
		if player.Team == nil and player.Character then assignTeam(player) end
	end
	local cowboys, sheriffs = teams.Cowboys:GetPlayers(), teams.Sheriffs:GetPlayers()
	local more, fewer = cowboys, teams.Sheriffs
	if #sheriffs > #cowboys then more, fewer = sheriffs, teams.Cowboys end
	for i = 1, math.abs(#cowboys - #sheriffs) // 2 do more[#more + 1 - i].Team = fewer end
end

local function livingEnemyPositions(player: Player): { Vector3 }
	local positions = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Team and other.Team ~= player.Team then
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 then
				table.insert(positions, root.Position)
			end
		end
	end
	return positions
end

-- A spawn part. In a match: the player's team (or "Any"), away from living enemies. In the lobby: any.
local function chooseSpawn(player: Player, spawns: Instance, inLobby: boolean): BasePart?
	local candidates: { BasePart } = {}
	for _, part in spawns:GetChildren() do
		local team = part:GetAttribute("Team")
		if part:IsA("BasePart") and (inLobby or team == (player.Team :: Team).Name or team == "Any") then
			table.insert(candidates, part)
		end
	end
	if #candidates == 0 then return nil end
	if inLobby then
		return candidates[random:NextInteger(1, #candidates)]
	end

	-- Rank by distance to the nearest living enemy, safest first.
	local enemies = livingEnemyPositions(player)
	local function safety(part: BasePart): number
		local nearest = math.huge
		for _, position in enemies do
			nearest = math.min(nearest, (part.Position - position).Magnitude)
		end
		return nearest
	end
	table.sort(candidates, function(a, b)
		return safety(a) > safety(b)
	end)
	return candidates[random:NextInteger(1, math.min(SPAWN_CHOICES, #candidates))]
end

-- Spawns (or respawns) the player: at the map's spawns with a revolver while they are in a match,
-- otherwise in the lobby without one. The `Armed` attribute tells RevolverService which.
function SpawnService.spawn(player: Player)
	if player.Parent == nil then return end
	local team = player.Team
	local info = TEAMS[if team then team.Name elseif random:NextInteger(1, 2) == 1 then "Cowboys" else "Sheriffs"]
	local characters = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Characters")
	local template = info and characters:FindFirstChild(info.character) :: Model?
	local armed = team ~= nil and Round.state() == "Playing"
	local spawns = if armed then MapService.matchSpawns() else MapService.lobbySpawns()
	local spawnPart = spawns and chooseSpawn(player, spawns, not armed)
	if template == nil or spawnPart == nil then
		warn(`[SpawnService] Can't spawn {player.Name}: missing character template or {if armed then "map" else "lobby"} spawn parts`)
		return
	end
	-- A freshly loaded map may not have reached this player yet: stream it in around the spawn first
	-- so they don't land on nothing. Gives up after Match.SpawnStreamTimeout and spawns anyway.
	if Workspace.StreamingEnabled then
		pcall(player.RequestStreamAroundAsync, player, spawnPart.Position, Match.SpawnStreamTimeout)
		if player.Parent == nil then return end
	end

	local character = template:Clone()
	character.Name = player.Name
	character:SetAttribute("Armed", armed)
	-- Counts this player's spawns, so a shot ID (player, spawn, ShotCount) never repeats after a respawn.
	spawnCounts[player] = (spawnCounts[player] or 0) + 1
	character:SetAttribute("SpawnIndex", spawnCounts[player])
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart

	-- Stand on top of the spawn part, facing the same way (flattened, so nobody spawns tilted).
	local top = spawnPart.Position + spawnPart.CFrame.UpVector * (spawnPart.Size.Y / 2)
	local height = humanoid.HipHeight + root.Size.Y / 2
	local look = spawnPart.CFrame.LookVector
	local facing = if Vector3.new(look.X, 0, look.Z).Magnitude > 0.01 then Vector3.new(look.X, 0, look.Z) else Vector3.zAxis
	local target = CFrame.lookAlong(top + Vector3.yAxis * height, facing)
	character:PivotTo(target * root.CFrame:ToObjectSpace(character:GetPivot()))

	-- Spawn protection: shots can't eliminate a player with a ForceField (ShotService checks for it).
	-- It ends only when the timer runs out, not on moving or shooting. Roblox's default bubble shows it.
	-- Only in a match: nobody can shoot in the lobby.
	if armed then
		local shield = Instance.new("ForceField")
		shield.Parent = character
		task.delay(Match.SpawnProtection, function()
			shield:Destroy()
		end)
	end

	humanoid.Died:Once(function()
		task.delay(Match.RespawnDelay, function()
			if player.Parent and player.Character == character then
				SpawnService.spawn(player)
			end
		end)
	end)

	local old = player.Character
	player.Character = character
	character.Parent = Workspace
	if old and old ~= character then
		old:Destroy()
	end
end

-- Start gameplay only once the player's device has loaded the game (and any pre-roll ad has ended).
local function whenLoaded(player: Player, callback: () -> ())
	if player.Presence == Enum.PlayerPresence.Connected then
		callback()
		return
	end
	local connection: RBXScriptConnection
	connection = player:GetPropertyChangedSignal("Presence"):Connect(function()
		if player.Presence == Enum.PlayerPresence.Connected then
			connection:Disconnect()
			callback()
		end
	end)
end

local function onPlay(player: Player)
	local now = os.clock()
	if now - (lastPlayAt[player] or -math.huge) < Match.PlayCooldown then return end
	lastPlayAt[player] = now
	-- Between matches there is nothing to press: fillTeams takes everyone.
	if player.Character == nil or player.Team or Round.state() ~= "Playing" then return end
	assignTeam(player)
	SpawnService.spawn(player)
end

local function onPlayer(player: Player)
	whenLoaded(player, function()
		SpawnService.spawn(player)
	end)
end

function SpawnService.start()
	Players.CharacterAutoLoads = false
	ensureTeams()
	Remotes.get("Play").OnServerEvent:Connect(onPlay)
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		spawnCounts[player] = nil
		lastPlayAt[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return SpawnService
