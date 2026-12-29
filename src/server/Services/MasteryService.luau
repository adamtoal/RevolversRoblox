--!strict
-- Gun mastery: counts the kills of each gun and remembers which charm hangs from it (Config/Charms; players read it with Shared/Mastery).
-- Saved: data.guns = { [gun] = { kills, charm? } }. charm "" = the player took it off; nil = never chose, then the first one hangs by itself.
-- Players only: nothing is counted for bots, though a kill on a bot counts like any other.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Charms = require(Shared:WaitForChild("Config"):WaitForChild("Charms") :: ModuleScript)
local Data = require(Shared:WaitForChild("Config"):WaitForChild("Data") :: ModuleScript)
local Mastery = require(Shared:WaitForChild("Mastery") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

local MasteryService = {}

local lastRequestAt: { [Player]: number } = {} -- plain table, cleared on leave

type Gun = { kills: number, charm: string? }

-- The saved record of one gun, or nil if it has none.
local function gunOf(data: any, gun: string): Gun?
	local saved = type(data.guns) == "table" and data.guns[gun]
	return if type(saved) == "table" and type(saved.kills) == "number" then saved else nil
end

local function show(player: Player, gun: string, saved: Gun)
	local charm = saved.charm
	Mastery.set(player, gun, saved.kills, if charm and Mastery.earned(saved.kills, charm) then charm else nil)
end

-- Shows the player every gun they have kills with, and nothing else.
function MasteryService.publish(player: Player)
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local folder = player:FindFirstChild("Mastery")
	if folder then folder:ClearAllChildren() end
	for gun in if type(profile.data.guns) == "table" then profile.data.guns else {} do
		local saved = gunOf(profile.data, gun)
		if saved then show(player, gun, saved) end
	end
end

-- One more kill with this gun. Never yields.
function MasteryService.addKill(player: Player, gun: string)
	local profile = PlayerDataService.get(player)
	if profile == nil then return end
	local data = profile.data
	if type(data.guns) ~= "table" then data.guns = {} end
	local saved: Gun = gunOf(data, gun) or { kills = 0 }
	data.guns[gun] = saved
	saved.kills += 1
	local first = Charms.List[1]
	if saved.charm == nil and saved.kills >= first.Kills then saved.charm = first.Id end
	PlayerDataService.markDirty(player)
	show(player, gun, saved)
end

-- charm "" takes it off.
local function onHangCharm(player: Player, gun: unknown, charm: unknown)
	if type(gun) ~= "string" or type(charm) ~= "string" or #gun > Data.MaxItemNameLength or #charm > Data.MaxItemNameLength then return end
	local now = os.clock()
	if now - (lastRequestAt[player] or -math.huge) < Data.EquipCooldown then return end
	lastRequestAt[player] = now
	local profile = PlayerDataService.get(player)
	local saved = profile and gunOf(profile.data, gun)
	if saved == nil or saved.charm == charm or not (charm == "" or Mastery.earned(saved.kills, charm)) then return end
	saved.charm = charm
	PlayerDataService.markDirty(player)
	show(player, gun, saved)
end

function MasteryService.start()
	Players.PlayerRemoving:Connect(function(player) lastRequestAt[player] = nil end)
	PlayerDataService.onLoaded(MasteryService.publish)
	Remotes.get("HangCharm").OnServerEvent:Connect(onHangCharm)
end

return MasteryService
