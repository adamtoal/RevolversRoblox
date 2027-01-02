--!strict
-- Teams, characters and spawning. Every player is a Cowboy or a Sheriff, never their own avatar.
-- Between matches everyone gets a team by themselves. Someone who joins while a match runs has none and waits in the
-- saloon: the `Play` remote puts them in that match, otherwise they are in the next one.
-- Someone who is in a menu when a match starts (remote `InMenu`) stays in the saloon too, also after closing it, until they press
-- Play or the next match. Until then the player attribute SittingOut is true.
-- Roblox's auto-spawning is off; this service spawns each player once they've finished loading, and
-- again RespawnDelay seconds after they die: in the lobby (no gun) or, during a match, at the map (MapService).

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")
local Workspace = game:GetService("Workspace")

local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Animations = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Animations") :: ModuleScript)
local Match = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits") :: ModuleScript)
local Round = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Round") :: ModuleScript)
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript)
local ArrivalService = require(script.Parent:WaitForChild("ArrivalService") :: ModuleScript)
local MapService = require(script.Parent:WaitForChild("MapService") :: ModuleScript)
local Navigation = require(script.Parent.Parent:WaitForChild("Bots"):WaitForChild("Navigation") :: ModuleScript)
local PartyService = require(script.Parent:WaitForChild("PartyService") :: ModuleScript)

-- Team name -> side (which version of an outfit they wear, Shared/Outfits) and team colour.
local TEAMS = {
	Cowboys = { side = "Cowboy", color = BrickColor.new("Bright orange") },
	Sheriffs = { side = "Sheriff", color = BrickColor.new("Bright blue") },
}
local STAND = 3 -- studs from a spawn part to the middle of someone standing on it
local PLAN_ANY = 3 -- studs a start of a Free-for-All may be worse than the best one, so it isn't always the same
local EYES = Vector3.yAxis * 1.5 -- from there
local COUNT = 3 -- seconds before the match starts that the camera has flown down to them

local SpawnService = {}

local spawnCounts: { [Participants.Participant]: number } = {} -- cleared on leave (not weak: Roblox can drop Instance keys early)
local lastMove: { [Participants.Participant]: number } = {} -- index in Animations.Spawn; cleared on leave
local coming: { [Participants.Participant]: Vector3 } = {} -- where someone is about to appear, so nobody else does next to it; cleared once they are there
local planned: { [Participants.Participant]: BasePart } = {} -- where they start a Free-for-All (planStart)
local lastPlayAt: { [Player]: number } = {} -- cleared on leave
local loaded: { [Player]: boolean } = {} -- their game has downloaded the saloon (or never said so for Match.LoadWait); cleared on leave
local leftTeam: { [Player]: string } = {} -- of a match someone walked out of: they can only come back on that side. Until the next match
local inMenu: { [Player]: boolean } = {} -- cleared on leave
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
	end
end

-- Everyone on a team, players before bots.
local function members(team: string): { Participants.Participant }
	local list = {}
	for _, who in Participants.all() do
		if Participants.team(who) == team then table.insert(list, who) end
	end
	return list
end

local function realPlayers(team: string): number
	local count = 0
	for _, player in Players:GetPlayers() do
		if player.Team and player.Team.Name == team then count += 1 end
	end
	return count
end

-- Join the smaller team; a coin flip if they're even. A player joins their party while that team has room, otherwise the
-- team with fewer players. BotService then takes out a bot there.
local function assignTeam(player: Participants.Participant)
	local party = if Participants.isBot(player) then nil else PartyService.team(player)
	if party and realPlayers(party) < Match.MaxPlayers // 2 then
		Participants.setTeam(player, party)
		return
	end
	local cowboys, sheriffs = #members("Cowboys"), #members("Sheriffs")
	if not Participants.isBot(player) then
		local a, b = realPlayers("Cowboys"), realPlayers("Sheriffs")
		if a ~= b then cowboys, sheriffs = a, b end
	end
	local coin = if random:NextInteger(1, 2) == 1 then "Cowboys" else "Sheriffs"
	Participants.setTeam(player, if cowboys < sheriffs then "Cowboys" elseif sheriffs < cowboys then "Sheriffs" else coin)
end

-- Even teams with every party on one of them (PartyService); bots fill up the smaller side.
local function evenTeams(players: { Player })
	local groups, current = PartyService.groups(players), {}
	if #groups == 1 and #Participants.bots() == 0 then -- nobody else to play against
		groups = {}
		for _, player in players do table.insert(groups, { player }) end
	end
	for _, player in players do current[player] = Participants.team(player) end
	for player, team in PartyService.sides(groups, current) do
		if team ~= current[player] then Participants.setTeam(player, team) end
	end
	for _, bot in Participants.bots() do
		if Participants.team(bot) == nil and Participants.character(bot) then assignTeam(bot) end
	end
	local cowboys, sheriffs = members("Cowboys"), members("Sheriffs")
	local more, fewer = cowboys, "Sheriffs"
	if #sheriffs > #cowboys then more, fewer = sheriffs, "Cowboys" end
	for i = 1, math.abs(#cowboys - #sheriffs) // 2 do
		local who = more[#more + 1 - i] -- bots come last
		if Participants.isBot(who) then Participants.setTeam(who, fewer) end
	end
end

-- Before a match (RoundService): a team for everyone who has loaded, and even teams after players left.
function SpawnService.fillTeams()
	table.clear(leftTeam)
	local players = {}
	for _, player in Players:GetPlayers() do
		if player.Team or player.Character and loaded[player] then table.insert(players, player) end
	end
	evenTeams(players)
end

-- Still on the first loading screen.
function SpawnService.isJoining(player: Player): boolean
	return not loaded[player]
end

-- A new vote (RoundService): everyone is in the next match again.
function SpawnService.clearSittingOut()
	for _, player in Players:GetPlayers() do player:SetAttribute("SittingOut", nil) end
end

-- The match is about to start (RoundService): whoever is in a menu stays out of it until they press Play. False, with the teams
-- unchanged, while that would leave too few, bots included.
function SpawnService.holdMenus(): boolean
	for player in inMenu do
		if player.Team then player:SetAttribute("SittingOut", true) end
	end
	local all = 0
	for _, who in Participants.all() do
		if Participants.team(who) == nil or who:GetAttribute("SittingOut") then continue end
		all += 1
	end
	if all < Match.LobbyMinPlayers then return false end
	local players = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("SittingOut") then player.Team = nil end
		if player.Team then table.insert(players, player) end
	end
	evenTeams(players)
	return true
end

-- Where everyone else is, or is about to appear: enemies, and all of them.
local function others(player: Participants.Participant): ({ Vector3 }, { Vector3 })
	local enemies, all = {}, {}
	for _, other in Participants.all() do
		if other == player or Participants.team(other) == nil then continue end
		local character = Participants.character(other)
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local position = coming[other] or (if root and humanoid and humanoid.Health > 0 then root.Position else nil)
		if position == nil then continue end
		table.insert(all, position)
		if Participants.enemies(player, other) then table.insert(enemies, position) end
	end
	return enemies, all
end

-- How good a spot is: studs to the nearest enemy, at most Match.SpawnFar. One who could see it counts as much closer.
local function safety(spot: Vector3, enemies: { Vector3 }): number
	local worst = Match.SpawnFar
	for _, enemy in enemies do
		local distance = (enemy - spot).Magnitude
		if distance * Match.SpawnSeen >= worst then continue end
		if Navigation.clear(enemy + EYES, spot + EYES) or Navigation.clear(enemy + EYES, spot) then distance *= Match.SpawnSeen end
		worst = math.min(worst, distance)
	end
	return worst
end

-- Where someone stands on a spawn part, at the height of their HumanoidRootPart.
local function bodyAt(part: BasePart): Vector3
	return part.Position + Vector3.yAxis * STAND
end

-- Free-for-All (RoundService, before everyone is put on the map): spots for all of them together, as far apart and as much out of
-- each other's sight as the map allows. One by one the last ones would get what is left.
function SpawnService.planStart()
	table.clear(planned)
	local spawns = MapService.matchSpawns()
	if spawns == nil or not Round.alone() then return end
	local people, parts = {}, {}
	for _, who in Participants.all() do
		if Participants.team(who) then table.insert(people, who) end
	end
	for _, part in spawns:GetChildren() do
		if part:IsA("BasePart") then table.insert(parts, part) end
	end
	if #parts < #people then return end
	local between: { { number } } = {}
	for i in parts do between[i] = {} end
	for i, part in parts do
		for j = i + 1, #parts do
			local score = safety(bodyAt(part), { bodyAt(parts[j]) })
			between[i][j], between[j][i] = score, score
		end
	end
	-- From every spot on: the next one is always the best with those already taken.
	local plans, best = {}, 0
	for first in parts do
		local taken, left, worst = { first }, {}, math.huge
		for i in parts do left[i] = if i == first then nil else between[first][i] end
		while #taken < #people do
			local pick, score = 0, -1
			for i, value in left do
				if value > score then pick, score = i, value end
			end
			worst = math.min(worst, score)
			table.insert(taken, pick)
			left[pick] = nil
			for i, value in left do left[i] = math.min(value, between[pick][i]) end
		end
		table.insert(plans, { taken = taken, worst = worst })
		best = math.max(best, worst)
	end
	random:Shuffle(plans)
	random:Shuffle(people)
	for _, plan in plans do
		if plan.worst < best - PLAN_ANY then continue end
		for i, who in people do planned[who] = parts[plan.taken[i]] end
		return
	end
end

-- A spot in the saloon with nobody on it or about to be; any if all are taken.
local function freeSpot(player: Participants.Participant, spots: { BasePart }): BasePart
	random:Shuffle(spots)
	for _, part in spots do
		local free = true
		for _, other in Participants.all() do
			if other == player then continue end
			local character = Participants.character(other)
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local position = coming[other] or (root and root.Position)
			if position and (position - bodyAt(part)).Magnitude < Match.LobbyApart then
				free = false
				break
			end
		end
		if free then return part end
	end
	return spots[1]
end

-- A spawn part. In a match: far from the enemies and out of their sight. Teams start on their own side, later anywhere;
-- in Free-for-All everywhere. In the lobby: a free one.
local function chooseSpawn(player: Participants.Participant, spawns: Instance, inLobby: boolean): BasePart?
	if Round.waiting() and planned[player] then return planned[player] end
	local candidates: { BasePart } = {}
	local own = not inLobby and not Round.alone()
	for _, part in spawns:GetChildren() do
		local team = part:GetAttribute("Team")
		if part:IsA("BasePart") and (not own or team == Participants.team(player) or team == "Any" and not Round.waiting()) then
			table.insert(candidates, part)
		end
	end
	if #candidates == 0 then return nil end
	if inLobby then
		return freeSpot(player, candidates)
	end

	local enemies, all = others(player)
	local scores, best = {}, -math.huge
	for _, part in candidates do
		local spot = bodyAt(part)
		local score = safety(spot, enemies)
		for _, position in all do
			if (position - spot).Magnitude < Match.SpawnApart then score -= Match.SpawnFar break end
		end
		scores[part] = score
		best = math.max(best, score)
	end
	local good = {}
	for part, score in scores do
		if score >= best - Match.SpawnAny then table.insert(good, part) end
	end
	return good[random:NextInteger(1, #good)]
end

-- Seconds from now until the gun flick of someone who comes in: as the camera gets to them.
function SpawnService.flickWait(): number
	return math.max(Match.EnterTime, Round.startsIn() - COUNT)
end

-- Spawns (or respawns) the player: at the map's spawns with a revolver while they are in a match,
-- otherwise in the lobby without one. The `Armed` attribute tells RevolverService which.
-- `standing`: the lobby character to replace where it stands (another outfit).
function SpawnService.spawn(player: Participants.Participant, standing: Model?)
	if player.Parent == nil then return end
	local team = Participants.team(player)
	local side = if team and TEAMS[team] then TEAMS[team].side
		elseif standing then standing:GetAttribute("Side") :: string
		elseif random:NextInteger(1, 2) == 1 then "Cowboy"
		else "Sheriff"
	local armed = team ~= nil and Round.state() == "Playing"
	local spawns = if armed then MapService.matchSpawns() elseif Participants.isBot(player) then MapService.lobbySpots() or MapService.lobbySpawns() else MapService.lobbySpawns()
	local spawnPart = spawns and chooseSpawn(player, spawns, not armed)
	if spawnPart == nil then
		warn(`[SpawnService] Can't spawn {player.Name}: missing {if armed then "map" else "lobby"} spawn parts`)
		return
	end
	if standing == nil then coming[player] = bodyAt(spawnPart) end
	-- A freshly loaded map may not have reached this player yet: stream it in around the spawn first
	-- so they don't land on nothing. Gives up after Match.SpawnStreamTimeout and spawns anyway.
	if Workspace.StreamingEnabled and not Participants.isBot(player) then
		pcall(player.RequestStreamAroundAsync, player, spawnPart.Position, Match.SpawnStreamTimeout)
		if player.Parent == nil then
			coming[player] = nil
			return
		end
		-- Someone may have come close meanwhile. The rest of the map is there by now too, so this doesn't wait again.
		if armed and not Round.waiting() and safety(bodyAt(spawnPart), (others(player))) < Match.SpawnClose then
			spawnPart = chooseSpawn(player, spawns :: Instance, false) or spawnPart
		end
	end

	-- Looked up only now: the saved outfit may have loaded while the map was streaming in.
	local character = Outfits.model(player:GetAttribute("EquippedCharacters"), side):Clone()
	character.Name = player.Name
	if Participants.isBot(player) then (character:FindFirstChildOfClass("Humanoid") :: Humanoid).DisplayName = Participants.displayName(player) end
	character:SetAttribute("Armed", armed)
	character:SetAttribute("Side", side)
	-- How they show off the gun as they appear (Config/Animations.Spawn): any but their last one.
	local before = Participants.character(player)
	local entering = armed and (before == nil or before:GetAttribute("Armed") ~= true) -- from the saloon: they still see the loading screen
	if armed then
		character:SetAttribute("ShowOffFrom", time() + (if entering then SpawnService.flickWait() else 0))
		local last = lastMove[player]
		local move = random:NextInteger(1, #Animations.Spawn - (if last then 1 else 0))
		if last and move >= last then move += 1 end
		lastMove[player] = move
		character:SetAttribute("SpawnMove", move)
	end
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
	if armed then character:SetAttribute("SpawnFacing", facing) end -- CameraController looks that way: the body turns with the old view before its owner sees it
	character:PivotTo(if standing then standing:GetPivot() else target * root.CFrame:ToObjectSpace(character:GetPivot()))

	-- Spawn protection: shots can't eliminate a player with a ForceField (ShotService checks for it).
	-- It ends when the timer runs out or with their first shot (ShotService), not on moving. GhostController draws it.
	-- Only in a match: nobody can shoot in the lobby.
	if armed then
		-- Not during the countdown: nobody can shoot then, and it would cover them.
		task.spawn(function()
			local counting = Round.waiting()
			while Round.loading() do task.wait() end
			task.wait(math.max(Round.startsIn() - 0.1, 0))
			if character.Parent == nil then return end
			local lasts = Match.SpawnProtection + (if entering and not counting then Match.EnterTime else 0)
			local shield = Instance.new("ForceField")
			shield.Visible = false
			shield:SetAttribute("Until", Workspace:GetServerTimeNow() + lasts)
			shield.Parent = character
			task.wait(lasts)
			shield:Destroy()
		end)
	end

	humanoid.Died:Once(function()
		task.delay(Match.RespawnDelay, function()
			-- The match just ended: a new character would stand in the saloon, far from the winners, and the map would vanish from
			-- their screen. RoundService takes everyone back in a moment.
			if Round.state() == "Ended" and Participants.team(player) then return end
			if player.Parent and Participants.character(player) == character then
				SpawnService.spawn(player)
			end
		end)
	end)

	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then part.CollisionGroup = Participants.BODIES end
	end

	local old = Participants.character(player)
	Participants.setCharacter(player, character)
	character.Parent = Workspace
	coming[player] = nil
	if old and old ~= character then
		old:Destroy()
	end
end

-- Another outfit: in the lobby it goes on at once, where they stand. In a match it waits for the next spawn.
local function dress(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or humanoid.Health <= 0 or character:GetAttribute("Armed") or Round.state() == "Playing" and player.Team then return end
	if Outfits.model(player:GetAttribute("EquippedCharacters"), character:GetAttribute("Side") :: string).Name ~= character:GetAttribute("Template") then
		SpawnService.spawn(player, character)
	end
end

-- Puts someone in the match that is running, or in the lobby.
function SpawnService.enter(who: Participants.Participant)
	if Round.state() == "Playing" then
		if leftTeam[who] then Participants.setTeam(who, leftTeam[who]) else assignTeam(who) end
	end
	SpawnService.spawn(who)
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
	player:SetAttribute("SittingOut", nil) -- a match that waits for its first player starts now (holdMenus)
	-- Between matches there is nothing to press: fillTeams takes everyone.
	if player.Character == nil or player.Team or Round.state() ~= "Playing" then return end
	SpawnService.enter(player)
end

-- Back to the saloon in the middle of a match; BotService sends a bot in. Play brings them back.
local function onLeave(player: Player)
	local now = os.clock()
	if now - (lastPlayAt[player] or -math.huge) < Match.PlayCooldown then return end
	lastPlayAt[player] = now
	if player.Character == nil or player.Team == nil or Round.state() ~= "Playing" then return end
	leftTeam[player] = player.Team.Name
	player.Team = nil
	SpawnService.spawn(player)
end

-- No rate limit: it only keeps the player themselves out of a match.
local function onInMenu(player: Player, open: unknown)
	if type(open) ~= "boolean" then return end
	inMenu[player] = open or nil
end

local function onPlayer(player: Player)
	player:GetAttributeChangedSignal("EquippedCharacters"):Connect(function() dress(player) end)
	if not ArrivalService.stays(player) then return end
	whenLoaded(player, function()
		task.delay(Match.LoadWait, function()
			if player.Parent then loaded[player] = true end
		end)
		SpawnService.spawn(player)
	end)
end

function SpawnService.start()
	Players.CharacterAutoLoads = false
	ensureTeams()
	-- Characters walk through each other. Each screen shows others a moment late, so bumping into one happened in another place
	-- than on the server: every step was corrected and worked out again, up to 400 a second (2026-12-29).
	PhysicsService:RegisterCollisionGroup(Participants.BODIES)
	PhysicsService:CollisionGroupSetCollidable(Participants.BODIES, Participants.BODIES, false)
	Remotes.get("Loaded").OnServerEvent:Connect(function(player: Player)
		if loaded[player] then return end
		loaded[player] = true
		if Round.loading() and player.Team == nil and player.Character then SpawnService.enter(player) end -- the match waited for them
	end)
	Remotes.get("Play").OnServerEvent:Connect(onPlay)
	Remotes.get("InMenu").OnServerEvent:Connect(onInMenu)
	Remotes.get("LeaveMatch").OnServerEvent:Connect(onLeave)
	Players.PlayerAdded:Connect(onPlayer)
	Participants.onRemoved(function(who)
		spawnCounts[who] = nil
		lastMove[who] = nil
		lastPlayAt[who], leftTeam[who], loaded[who] = nil, nil, nil
		inMenu[who], coming[who], planned[who] = nil, nil, nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return SpawnService
