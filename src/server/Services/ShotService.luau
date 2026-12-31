--!strict
-- Decides what every shot hit. Server only, outside the simulation.
-- The Combat simulation group bumps `ShotCount` and records `ShotDirection` on the shooter's root when a
-- shot is allowed (alive, cooldown passed): that part is server-authoritative and can't be faked.
-- The shooter's client also sends a ShotReport for that shot (Client/Controllers/ShotReportController):
-- when it fired, where its gun was, and where it drew each other character. The report never says
-- what was hit; the server uses it only to rebuild what the shooter saw, within limits:
--   origin: the gun, or the eyes in first person (ShotFromHead, from the simulation). The client's position of it if within
--     Combat.MaxOriginGap of the server's copy and no wall is between the server's torso and it; otherwise the server's.
--   direction: always ShotDirection from the simulation.
--   targets: each other character rewound (Server/Services/HitHistory) to the time the shooter's
--     screen showed them, never more than Combat.MaxRewind back.
-- Then: the ray against those rewound hitboxes (Config/Combat.HitboxParts, hat included), the
-- nearest box wins, and walls (at their live positions) in front of it block the shot.
-- With no report within ShotReportTimeout, the server's gun and a ping estimate are used.
-- A bot has no screen and no delay: its shots are decided at once, with everyone where they are now.
-- Finally it eliminates a living, unprotected enemy, resets the killer's cooldowns and tells every client (effects, kill feedback).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared:WaitForChild("Config"):WaitForChild("Combat") :: ModuleScript)
local Charm = require(Shared:WaitForChild("Charm") :: ModuleScript)
local Mastery = require(Shared:WaitForChild("Mastery") :: ModuleScript)
local HitBoxes = require(Shared:WaitForChild("HitBoxes") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Revolver = require(Shared:WaitForChild("Revolver") :: ModuleScript)
local Validate = require(Shared:WaitForChild("Validate") :: ModuleScript)
local AccountBadgeService = require(script.Parent:WaitForChild("AccountBadgeService") :: ModuleScript)
local RoundService = require(script.Parent:WaitForChild("RoundService") :: ModuleScript)
local HitDebugService = require(script.Parent:WaitForChild("HitDebugService") :: ModuleScript)
local HitHistory = require(script.Parent:WaitForChild("HitHistory") :: ModuleScript)
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService") :: ModuleScript)
local MasteryService = require(script.Parent:WaitForChild("MasteryService") :: ModuleScript)
local MedalService = require(script.Parent:WaitForChild("MedalService") :: ModuleScript)

local REPORT_KEEP = 1 -- seconds an early report waits for its shot
local MAX_REPORTS_WAITING = 4 -- per player
local MAX_VIEWS = 16

type Shot = {
	player: Participants.Participant,
	character: Model,
	key: string,
	direction: Vector3,
	detectedAt: number, -- server time
	detectedClock: number, -- os.clock(), for the timeout
	muzzle: Vector3, -- server's copy of the gun, or of the head in first person
	fromHead: boolean,
	torso: Vector3,
	inAir: boolean, -- for medals: how the shooter was moving
	rolled: boolean,
}

type Report = {
	player: Player,
	fireTime: number,
	origin: Vector3,
	views: { [Model]: Vector3 },
	receivedClock: number,
}

local ShotService = {}

-- Last ShotCount handled, per character root (a new character starts again at 0).
-- A plain table, cleared when the root is destroyed: Roblox can drop Instance keys from a weak table while
-- the part still exists, which made old shots get handled a second time.
local handled: { [BasePart]: number } = {}
local waitingShots: { [string]: Shot } = {}
local waitingReports: { [string]: Report } = {}
local reportCounts: { [Player]: number } = {}

local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude

local function shotKey(player: Participants.Participant, spawnIndex: number, count: number): string
	return `{Participants.id(player)}:{spawnIndex}:{count}`
end

local function alive(model: Model): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- A kill makes everything ready at once: the revolver, the roll and the double jump (also a second one in the same jump).
-- The simulation reads these on its next step; the killer's own device follows. A roll that is going on just finishes.
local function refresh(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil then return end
	local now = time() -- now, not 0: the horseshoe under the crosshair flashes when it becomes ready
	for _, name in { "FireReadyAt", "AbilityReadyAt" } do
		root:SetAttribute(name, math.min(root:GetAttribute(name) or 0, now))
	end
	root:SetAttribute("DoubleJumpUsed", false)
end

local function resolve(shot: Shot, report: Report?)
	local now = Workspace:GetServerTimeNow()
	local character = shot.character
	local notes = {}
	local bot = Participants.isBot(shot.player)

	-- Where the shot starts.
	local origin = shot.muzzle
	if report then
		local gap = (report.origin - shot.muzzle).Magnitude
		if gap <= Combat.MaxOriginGap then
			origin = report.origin
		else
			table.insert(notes, string.format("report %s %.1f studs off, used server's", if shot.fromHead then "head" else "gun", gap))
		end
	else
		table.insert(notes, "no report")
	end

	-- When the shooter fired, on the server clock.
	local fireTime = if report
		then math.clamp(report.fireTime, shot.detectedAt - Combat.MaxRewind, shot.detectedAt)
		elseif bot then now
		else shot.detectedAt - shot.player:GetNetworkPing() - Combat.FallbackFireDelay

	-- Every other living character, rewound to when the shooter saw it.
	local targets = HitHistory.targets()
	local exclude: { Instance } = {}
	local bestDistance, bestBox, bestTarget = math.huge, nil, nil
	local longestRewind = 0
	for _, target in targets do
		table.insert(exclude, target)
		if target == character or not alive(target) then continue end
		local seenAt = if bot then fireTime else fireTime - Combat.DefaultViewDelay
		local view = report and report.views[target]
		if view then
			local t, distance = HitHistory.matchTime(target, view, fireTime - Combat.MaxViewDelay, fireTime + 0.05)
			if t and distance <= Combat.ViewMatchTolerance then
				seenAt = t
			end
		end
		seenAt = math.max(seenAt, now - Combat.MaxRewind)
		longestRewind = math.max(longestRewind, now - seenAt)
		local boxes = HitHistory.at(target, seenAt)
		if boxes then
			local distance, box = HitBoxes.raycast(origin, shot.direction, Combat.MaxRange, boxes, Combat.HitboxPadding)
			if distance and distance < bestDistance then
				bestDistance, bestBox, bestTarget = distance, box, target
			end
		end
	end

	-- Walls, at their live positions. Characters are only ever hit through their rewound boxes.
	local debugFolder = Workspace:FindFirstChild("HitDebug")
	if debugFolder then
		table.insert(exclude, debugFolder)
	end
	worldParams.FilterDescendantsInstances = exclude
	local hitPosition: Vector3
	local hitNormal: Vector3? = nil
	local hitPart: BasePart? = nil
	local victimModel: Model? = nil
	local reason: string

	-- The gun poking into a wall, or a reported gun position on the far side of one, hits that wall.
	local clipped = Workspace:Raycast(shot.torso, origin - shot.torso, worldParams)
	local wall = if clipped then nil else Workspace:Raycast(origin, shot.direction * math.min(bestDistance, Combat.MaxRange), worldParams)
	if clipped then
		hitPosition, hitNormal, hitPart = clipped.Position, clipped.Normal, clipped.Instance :: BasePart
		reason = `blocked at the gun by {clipped.Instance:GetFullName()}`
	elseif wall then
		hitPosition, hitNormal, hitPart = wall.Position, wall.Normal, wall.Instance :: BasePart
		reason = if bestTarget then `blocked by {wall.Instance:GetFullName()}` else `miss (hit {wall.Instance:GetFullName()})`
	elseif bestTarget and bestBox then
		hitPosition = origin + shot.direction * bestDistance
		hitPart = (bestTarget:FindFirstChild(bestBox.name, true) :: BasePart?)
		victimModel = bestTarget
		reason = `hit {bestTarget.Name}.{bestBox.name}`
	else
		hitPosition = origin + shot.direction * Combat.MaxRange
		reason = "miss (nothing hit)"
	end

	-- Elimination: any hit on a living enemy, wherever it lands (no headshot bonus), unless they have
	-- spawn protection (a ForceField from SpawnService). The shot still stops on them.
	local victim: Participants.Participant? = nil
	local victimInAir = false
	if victimModel then
		local target = Participants.fromCharacter(victimModel)
		local humanoid = victimModel:FindFirstChildOfClass("Humanoid")
		local protected = victimModel:FindFirstChildOfClass("ForceField") ~= nil
		if target and humanoid and humanoid.Health > 0 and Participants.enemies(shot.player, target) and not protected then
			victimInAir = MedalService.inAir(victimModel)
			humanoid.Health = 0
			victim = target
			reason ..= " (eliminated)"
		else
			reason ..= ` ({if protected then "spawn protected" elseif target == nil then "not a player" elseif not Participants.enemies(shot.player, target) then "same team" else "already dead"})`
		end
	end

	Remotes.get("ShotFired"):FireAllClients(shot.player, hitPosition, hitNormal, hitPart)
	if victim then
		refresh(character)
		local bounty = RoundService.addKill(shot.player, victim)
		-- The killer's equipped death, so every screen plays the same one (DeathController).
		Remotes.get("Eliminated"):FireAllClients(shot.player, victim, LoadoutService.equipped(shot.player, "Eliminations"))
		if RoundService.isPlaying() then
			AccountBadgeService.onKill(shot.player, victim)
			local gun = character:FindFirstChild("Revolver") -- the one in the hand: a newly equipped one comes with the next spawn
			local skin = gun and gun:GetAttribute("Skin")
			if gun and not bot and type(skin) == "string" then
				MasteryService.addKill(shot.player, skin)
				Charm.count(gun, (Mastery.get(shot.player, skin)))
			end
			MedalService.onKill(shot.player, victim, { distance = (hitPosition - origin).Magnitude, inAir = shot.inAir, rolled = shot.rolled, victimInAir = victimInAir, bounty = bounty })
		end
	end

	table.insert(notes, 1, string.format("rewind %d ms, %s from %s", math.round(longestRewind * 1000), if shot.fromHead then "head" else "gun", if origin == shot.muzzle then "server" else "report"))
	if bot then return end
	HitDebugService.onServerShot({
		shooter = shot.player,
		character = character,
		shotId = shot.key,
		time = now,
		origin = origin,
		direction = shot.direction,
		hitPosition = hitPosition,
		hitPart = hitPart,
		victim = if victim then victimModel else nil,
		reason = `{reason} [{table.concat(notes, ", ")}]`,
	})
end

-- A new ShotCount on a root: note the shot, then decide it now (report already here) or once it comes.
local function onShot(player: Participants.Participant, character: Model, root: BasePart, count: number)
	local shield = character:FindFirstChildOfClass("ForceField")
	if shield then shield:Destroy() end -- whoever shoots gives up their spawn protection
	local direction = root:GetAttribute("ShotDirection")
	if not Validate.direction(direction) then return end
	local fromHead = root:GetAttribute("ShotFromHead") == true and not Participants.isBot(player)
	local head = character:FindFirstChild("Head") :: BasePart?
	local muzzle = if fromHead then head and head.Position else Revolver.origin(character)
	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	if muzzle == nil or torso == nil then return end
	local key = shotKey(player, character:GetAttribute("SpawnIndex") or 0, count)
	local shot: Shot = {
		player = player,
		character = character,
		key = key,
		direction = (direction :: Vector3).Unit,
		detectedAt = Workspace:GetServerTimeNow(),
		detectedClock = os.clock(),
		muzzle = muzzle,
		fromHead = fromHead,
		torso = torso.Position,
		inAir = MedalService.inAir(character),
		rolled = MedalService.rolled(character),
	}
	local report = waitingReports[key]
	if Participants.isBot(player) then
		resolve(shot, nil)
	elseif report then
		waitingReports[key] = nil
		reportCounts[player] = math.max(0, (reportCounts[player] or 1) - 1)
		resolve(shot, report)
	else
		waitingShots[key] = shot
	end
end

-- The shooter's report for one shot. Every value is checked; anything wrong drops the report (the shot
-- then falls back to the server's gun), it can never create a shot or name a hit.
local function onReport(player: Player, data: any)
	if type(data) ~= "table" then return end
	local spawnIndex, count, fireTime, origin = data.spawnIndex, data.shotCount, data.fireTime, data.origin
	if type(spawnIndex) ~= "number" or type(count) ~= "number" or type(fireTime) ~= "number" then return end
	if typeof(origin) ~= "Vector3" or origin.Magnitude ~= origin.Magnitude or origin.Magnitude > 1e6 then return end
	if fireTime ~= fireTime or math.abs(fireTime - Workspace:GetServerTimeNow()) > REPORT_KEEP + Combat.MaxRewind then return end

	local views: { [Model]: Vector3 } = {}
	if type(data.views) == "table" then
		for i, item in data.views do
			if i > MAX_VIEWS then break end
			if type(item) == "table" and typeof(item.target) == "Instance" and item.target:IsA("Model")
				and typeof(item.root) == "Vector3" and item.root.Magnitude == item.root.Magnitude then
				views[item.target] = item.root
			end
		end
	end
	local report: Report = { player = player, fireTime = fireTime, origin = origin, views = views, receivedClock = os.clock() }

	local key = shotKey(player, spawnIndex, count)
	local shot = waitingShots[key]
	if shot then
		waitingShots[key] = nil
		resolve(shot, report)
	elseif waitingReports[key] == nil and (reportCounts[player] or 0) < MAX_REPORTS_WAITING then
		waitingReports[key] = report
		reportCounts[player] = (reportCounts[player] or 0) + 1
	end
end

function ShotService.start()
	Remotes.get("ShotReport").OnServerEvent:Connect(onReport)
	Players.PlayerRemoving:Connect(function(player)
		reportCounts[player] = nil
	end)

	RunService.PostSimulation:Connect(function()
		for _, player in Participants.all() do
			local character = Participants.character(player)
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if character == nil or root == nil then continue end
			local count = root:GetAttribute("ShotCount") or 0
			if handled[root] == nil then
				handled[root] = 0
				root.Destroying:Once(function()
					handled[root] = nil
				end)
			end
			if count > (handled[root] :: number) then
				handled[root] = count
				onShot(player, character, root, count)
			end
		end

		-- Shots whose report didn't come in time, and reports whose shot never came.
		local clock = os.clock()
		for key, shot in waitingShots do
			if clock - shot.detectedClock > Combat.ShotReportTimeout then
				waitingShots[key] = nil
				resolve(shot, nil)
			end
		end
		for key, report in waitingReports do
			if clock - report.receivedClock > REPORT_KEEP then
				waitingReports[key] = nil
				reportCounts[report.player] = math.max(0, (reportCounts[report.player] or 1) - 1)
			end
		end
	end)
end

return ShotService
