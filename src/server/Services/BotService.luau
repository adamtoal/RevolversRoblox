--!strict
-- Makes and removes bots. A bot is a record in ReplicatedStorage.Bots (Shared/Participants); teams, spawning, guns, shots
-- and scores are done by the same services as for players. Bots/Walker moves them; they don't fight yet.
-- Only developers can add them (Config/Bots.DevControls); filling matches by itself comes later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Bots = require(Config:WaitForChild("Bots") :: ModuleScript)
local Data = require(Config:WaitForChild("Data") :: ModuleScript) :: any
local Match = require(Config:WaitForChild("Match") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local HitDebugService = require(script.Parent:WaitForChild("HitDebugService") :: ModuleScript)
local SpawnService = require(script.Parent:WaitForChild("SpawnService") :: ModuleScript)
local Debug = require(script.Parent.Parent:WaitForChild("Bots"):WaitForChild("Debug") :: ModuleScript)
local Walker = require(script.Parent.Parent.Bots:WaitForChild("Walker") :: ModuleScript)

local BotService = {}

local walkers: { [Participants.Participant]: Walker.Walker } = {} -- cleared when a bot goes
local cost = 0 -- seconds one frame of all bots takes, smoothed
local made = 0 -- never reused, so an old shot can't be mistaken for a new bot's
local lastSetAt: { [Player]: number } = {} -- cleared on leave

function BotService.add(): Participants.Participant
	made += 1
	local bot = Instance.new("Folder")
	bot.Name = `Bot{made}`
	bot:SetAttribute("DisplayName", `Bot {made}`)
	for tab, item in Data.DefaultEquipped do bot:SetAttribute("Equipped" .. tab, item) end
	local character = Instance.new("ObjectValue")
	character.Name = "Character"
	character.Parent = bot
	bot.Parent = Participants.folder
	SpawnService.enter(bot)
	walkers[bot] = Walker.new(bot)
	return bot
end

function BotService.remove(bot: Participants.Participant)
	walkers[bot] = nil
	local character = Participants.character(bot)
	bot:Destroy()
	if character then character:Destroy() end
end

-- Adds or removes bots until there are `count`, never more than the match has room for.
function BotService.setCount(count: number)
	count = math.clamp(count, 0, math.max(Match.MaxPlayers - #Players:GetPlayers(), 0))
	local bots = Participants.bots()
	for i = #bots, count + 1, -1 do BotService.remove(bots[i]) end
	for _ = #bots + 1, count do BotService.add() end
	print(`[BotService] {count} bots`)
end

local function onSetBots(player: Player, count: unknown)
	if not Bots.DevControls or not HitDebugService.activeFor(player) then return end
	if count == "Paths" then
		Debug.toggle()
		return
	end
	if type(count) ~= "number" or count ~= count or count % 1 ~= 0 then return end
	local now = os.clock()
	if now - (lastSetAt[player] or -math.huge) < Bots.SetCooldown then return end
	lastSetAt[player] = now
	BotService.setCount(count)
end

local function step(dt: number)
	local started = os.clock()
	for _, walker in walkers do walker:step(dt) end
	cost += (os.clock() - started - cost) * 0.05
	Debug.step(walkers, cost)
end

function BotService.start()
	RunService.Heartbeat:Connect(step)
	Remotes.get("SetBots").OnServerEvent:Connect(onSetBots)
	Players.PlayerRemoving:Connect(function(player) lastSetAt[player] = nil end)
end

return BotService
