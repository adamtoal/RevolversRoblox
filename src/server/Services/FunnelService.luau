--!strict
-- Counts for the Creator Dashboard (Analytics > Funnels and Custom) how far players get: new players, every match, and the shop. Steps: Config/Funnels.
-- Only real players, and never the owner. Studio only prints: Roblox counts nothing from there.
-- Roblox takes a step that was skipped as done. So a new player's step is only sent once the one before it was: someone who never
--   eliminated anyone stays at "First shot", however many matches they finish.
-- Saved: data.funnel = the last step of NewPlayer that was sent (from step 3 on; the first two need no memory, Roblox counts them once).

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Funnels = require(Shared:WaitForChild("Config"):WaitForChild("Funnels") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local isAdmin = require(Shared:WaitForChild("Admin") :: ModuleScript)
local ArrivalService = require(script.Parent:WaitForChild("ArrivalService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

type Visit = { id: string, step: number, at: number }
type Fields = { [string]: string }

local FunnelService = {}

local STUDIO = RunService:IsStudio()
local matchId = "" -- new for every match
local playing: { [Player]: Fields } = {} -- who has been in this match, also if they walked out of it. Plain tables, cleared on leave
local visits: { [Player]: Visit } = {} -- to the shop
local inSaloon: { [Player]: boolean } = {}

-- Never throws: counting must not get in the way of what is counted.
local function send(player: Player, what: string, call: () -> ())
	if STUDIO then
		print(`[Funnels] {player.Name}: {what}`)
	elseif not isAdmin(player) then
		local ok, problem = pcall(call)
		if not ok then warn(`[Funnels] {what}: {problem}`) end
	end
end

local function newPlayer(player: Player, step: number)
	local name = Funnels.NewPlayer[step]
	send(player, `New player {step} {name}`, function() AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name) end)
end

-- The step a new player is at, or nil when that can't be known.
local function stepOf(player: Player): number?
	local profile = PlayerDataService.get(player)
	if profile == nil or not profile.saving then return nil end
	return if type(profile.data.funnel) == "number" then profile.data.funnel else 2
end

local function reach(player: Player, step: number)
	local profile = PlayerDataService.get(player)
	if profile == nil or stepOf(player) ~= step - 1 then return end
	profile.data.funnel = step
	PlayerDataService.markDirty(player)
	newPlayer(player, step)
end

local function funnel(player: Player, which: any, id: string, step: number, fields: Fields?)
	local name = which.Steps[step]
	send(player, `{which.Name} {step} {name}`, function() AnalyticsService:LogFunnelStepEvent(player, which.Name, id, step, name, fields) end)
end

---------------------------------------------------------------- matches

local function startMatch(player: Player)
	if playing[player] or player.Team == nil or Round.state() ~= "Playing" or Round.waiting() then return end
	local step = stepOf(player)
	local map = (Round.folder() :: Instance):GetAttribute("Map")
	local fields = {
		[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = `Mode - {Round.mode()}`,
		[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = `Map - {map}`,
		[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = if step == nil then "Player - Unknown" elseif step < Funnels.FirstMatchDone then "Player - New" else "Player - Experienced",
	}
	playing[player] = fields
	funnel(player, Funnels.Match, matchId, 1, fields)
	for _, first in { 3, 7, 8 } do -- a first, second or third match
		if step == first - 1 then reach(player, first) end
	end
end

local function onRound()
	if Round.state() == "Playing" and not Round.waiting() then
		table.clear(playing)
		matchId = HttpService:GenerateGUID(false)
		for _, player in Players:GetPlayers() do startMatch(player) end
	elseif Round.state() == "Ended" then
		for player, fields in playing do
			if player.Team == nil then continue end -- back in the saloon: they left it
			local kills = (player:GetAttribute("RoundKills") or 0) :: number
			funnel(player, Funnels.Match, matchId, 2, fields)
			send(player, `{Funnels.KillsEvent}: {kills}`, function() AnalyticsService:LogCustomEvent(player, Funnels.KillsEvent, kills, fields) end)
			reach(player, 6)
		end
		table.clear(playing)
	end
end

---------------------------------------------------------------- the shop

local function visit(player: Player): Visit
	local new = { id = HttpService:GenerateGUID(false), step = 1, at = os.clock() }
	visits[player] = new
	funnel(player, Funnels.Shop, new.id, 1)
	return new
end

local function onShop(player: Player)
	local last = visits[player]
	if last == nil or os.clock() - last.at >= Funnels.ShopCooldown then visit(player) end
end

local function onWindow(player: Player)
	if not player:GetAttribute("RobuxWindow") then return end
	local now = visits[player] or visit(player)
	if now.step ~= 1 then return end
	now.step = 2
	funnel(player, Funnels.Shop, now.id, 2)
end

-- ShopService, once something for Robux is paid and given. A receipt of an earlier visit to the game has no window before it.
function FunnelService.paid(player: Player)
	local now = visits[player]
	if now == nil or now.step ~= 2 then return end
	now.step = 3
	funnel(player, Funnels.Shop, now.id, 3)
end

local function add(player: Player)
	newPlayer(player, 1)
	player:GetPropertyChangedSignal("Team"):Connect(function() startMatch(player) end)
	player:GetAttributeChangedSignal("RobuxWindow"):Connect(function() onWindow(player) end)
	player:GetAttributeChangedSignal("RoundKills"):Connect(function()
		if playing[player] and (player:GetAttribute("RoundKills") :: number) > 0 then
			reach(player, 4) -- the shot that did it may be told a moment later
			reach(player, 5)
		end
	end)
end

function FunnelService.start()
	Players.PlayerRemoving:Connect(function(player) playing[player], visits[player], inSaloon[player] = nil, nil, nil end)
	Players.PlayerAdded:Connect(add)
	for _, player in Players:GetPlayers() do task.spawn(add, player) end

	Remotes.get("Loaded").OnServerEvent:Connect(function(player: Player)
		if inSaloon[player] then return end
		inSaloon[player] = true
		if ArrivalService.stays(player) then newPlayer(player, 2) end
	end)
	Remotes.get("ShotReport").OnServerEvent:Connect(function(player: Player)
		if playing[player] then reach(player, 4) end
	end)
	Remotes.get("ShopOpened").OnServerEvent:Connect(onShop)

	local round = ReplicatedStorage:WaitForChild(Round.FOLDER_NAME)
	round:GetAttributeChangedSignal("Waiting"):Connect(onRound)
	round:GetAttributeChangedSignal("State"):Connect(function() if Round.state() == "Ended" then onRound() end end)
end

return FunnelService
