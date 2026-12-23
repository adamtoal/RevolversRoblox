--!strict
-- Studio-only test key for the map vote until adamtoal's vote UI exists (Config/HitDebug.MapVoteKey).
-- Each press votes for the next map offered in ReplicatedStorage.Round, through the real MapVote
-- remote, so the server checks it like any vote. Remove when the UI sends votes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HitDebug = require(Shared:WaitForChild("Config"):WaitForChild("HitDebug") :: ModuleScript)
local Match = require(Shared:WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

local MapVoteTestController = {}

local choice = 0

local function offered(): { string }
	local names = {}
	local folder = Round.folder()
	if folder then
		for i = 1, Match.MapVoteOptions do
			local name = folder:GetAttribute(`MapOption{i}`)
			if type(name) == "string" then
				table.insert(names, name)
			end
		end
	end
	return names
end

function MapVoteTestController.start()
	if not RunService:IsStudio() or not HitDebug.Enabled then return end
	local remote = Remotes.get("MapVote")
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= HitDebug.MapVoteKey then return end
		local names = offered()
		if #names == 0 then
			print("[MapVote] no vote open")
			return
		end
		choice = choice % #names + 1
		remote:FireServer(names[choice])
		print(`[MapVote] voted {names[choice]} (options: {table.concat(names, ", ")})`)
	end)
end

return MapVoteTestController
