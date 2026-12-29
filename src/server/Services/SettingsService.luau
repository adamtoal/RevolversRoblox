--!strict
-- Keeps each player's settings (Config/Settings) in their data and gives them back as attributes on Player.Settings.
-- After that the client changes its own copy and sends it here to be saved; nothing is sent back, so a slider never jumps.
-- The roll key is set here, on the player's RollAction, because the server runs the same input as the client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Settings = require(Shared:WaitForChild("Config"):WaitForChild("Settings") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

local FOLDER_NAME = "Settings"

local SettingsService = {}

local lastSaveAt: { [Player]: number } = {} -- cleared on leave

-- Simulation names each binding after its key. The default also works with the right Ctrl.
local function bindRoll(player: Player, key: string)
	local context = player:WaitForChild("GameplayContext", 10)
	local action = context and context:FindFirstChild("RollAction")
	local first, second = action and action:FindFirstChild("LeftControl"), action and action:FindFirstChild("RightControl")
	if first == nil or second == nil then return end
	(first :: InputBinding).KeyCode = (Enum.KeyCode :: any)[key];
	(second :: InputBinding).KeyCode = if key == Settings.Defaults.RollKey then Enum.KeyCode.RightControl else Enum.KeyCode.Unknown
end

local function publish(player: Player, values: { [string]: Settings.Value })
	local folder = player:FindFirstChild(FOLDER_NAME) or Instance.new("Configuration")
	for name, value in values do folder:SetAttribute(name, value) end
	folder.Name, folder.Parent = FOLDER_NAME, player
	bindRoll(player, values.RollKey :: string)
end

local function onSave(player: Player, raw: unknown)
	if type(raw) ~= "table" then return end
	local now = os.clock()
	if now - (lastSaveAt[player] or -math.huge) < Settings.SaveCooldown then return end
	lastSaveAt[player] = now
	local profile = PlayerDataService.get(player)
	if profile == nil then return end -- still loading: the saved ones are on their way
	local values = Settings.clean(raw)
	profile.data.settings = values
	PlayerDataService.markDirty(player)
	bindRoll(player, values.RollKey :: string)
	local folder = player:FindFirstChild(FOLDER_NAME)
	if folder then folder:SetAttribute("Trading", values.Trading) end -- the one that other players' screens read
end

function SettingsService.start()
	local function onPlayer(player: Player) publish(player, Settings.clean(nil)) end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do task.spawn(onPlayer, player) end
	Players.PlayerRemoving:Connect(function(player) lastSaveAt[player] = nil end)
	PlayerDataService.onLoaded(function(player, profile) publish(player, Settings.clean(profile.data.settings)) end)
	Remotes.get("SaveSettings").OnServerEvent:Connect(onSave)
end

return SettingsService
