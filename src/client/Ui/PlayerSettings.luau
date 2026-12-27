--!strict
-- This player's settings, for every screen that follows one. SettingsService fills Player.Settings and saves what is set here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Settings = require(Shared:WaitForChild("Config"):WaitForChild("Settings") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

local folder = Players.LocalPlayer:WaitForChild("Settings")

local PlayerSettings = {}

local changes = 0

function PlayerSettings.get(name: string): any
	local value = folder:GetAttribute(name)
	return if value == nil then Settings.Defaults[name] else value
end

-- Calls back now and after every change.
function PlayerSettings.follow(name: string, callback: (any) -> ())
	folder:GetAttributeChangedSignal(name):Connect(function() callback(PlayerSettings.get(name)) end)
	callback(PlayerSettings.get(name))
end

local function save()
	local all = {}
	for name in Settings.Defaults do all[name] = PlayerSettings.get(name) end
	Remotes.get("SaveSettings"):FireServer(all)
end

-- Works at once; saved a moment after the last change.
function PlayerSettings.set(name: string, value: Settings.Value)
	local checked = Settings.check(name, value)
	if checked == nil or checked == PlayerSettings.get(name) then return end
	folder:SetAttribute(name, checked)
	changes += 1
	local mine = changes
	task.delay(Settings.SaveAfter, function()
		if mine == changes then save() end
	end)
end

return PlayerSettings
