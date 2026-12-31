--!strict
-- Loading screens in and out of a match (UI: adamtoal): the map while everyone is put on it, the saloon on the way back.
-- They only cover what happens anyway and open as soon as you are there; before a match, as soon as everyone is (RoundService). The screen itself: ReplicatedFirst.First.LoadingScreen.
-- A map's big picture is the attribute Loading on Assets.MapCards.<MapName> (without one: Icon).

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local First = ReplicatedFirst:WaitForChild("First")
local Config = require(First:WaitForChild("Config") :: ModuleScript) :: any
local Downloads = require(First:WaitForChild("Downloads") :: ModuleScript) :: any
local LoadingScreen = require(First:WaitForChild("LoadingScreen") :: ModuleScript) :: any
local Match = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Match") :: ModuleScript)
local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits") :: ModuleScript)
local Participants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Participants") :: ModuleScript)
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes") :: ModuleScript)
local Round = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Round") :: ModuleScript)

local GROUND = 30 -- studs under you the map has to be there
local STEADY = 0.5 -- seconds it has to be there without the game freezing, which it does on a slow PC as the map arrives
local FREEZE = 0.25 -- seconds; a longer frame counts as one

local LoadingController = {}

local me = Players.LocalPlayer
local due = 0 -- goes up with every state, so an old delay knows to stop

local function armed(): boolean
	return me.Character ~= nil and me.Character:GetAttribute("Armed") == true
end

local function onGround(): boolean
	local character = me.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character == nil or root == nil then return false end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	return Workspace:Raycast(root.Position, Vector3.yAxis * -GROUND, params) ~= nil
end

local function cards(): Instance?
	return ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("MapCards")
end

local function toMatch(map: string)
	local all = cards()
	local card = all and all:FindFirstChild(map)
	local since, last, told = os.clock(), os.clock(), false
	LoadingScreen.cover("Match", {
		mode = Round.mode(),
		name = card and card:GetAttribute("DisplayName") or map,
		picture = card and (card:GetAttribute("Loading") or card:GetAttribute("Icon")),
	}, function()
		local now = os.clock()
		if now - last > FREEZE or not (armed() and onGround()) then since = now end
		last = now
		if not told and not Round.waiting() then return armed() and onGround() end -- the match is already going
		if now - since < STEADY and not told then return false end
		if not told then Remotes.get("MapReady"):FireServer() end
		told = true
		return not Round.loading() and Round.startsIn() <= Match.EnterTime + Match.IntroTime
	end)
end

local function toLobby()
	LoadingScreen.cover("Lobby", nil, function()
		return me.Character ~= nil and not armed() and onGround()
	end)
end

-- What someone in the next match brings: their gun with its effects, and their outfit for either side.
local function getFor(who: Participants.Participant)
	local assets = ReplicatedStorage:WaitForChild("Assets") :: any
	local things: { any } = {}
	local gun = who:GetAttribute("EquippedRevolvers")
	for _, folder in { assets.Revolvers, assets.Effects.Skins } do
		local found = if type(gun) == "string" then folder:FindFirstChild(gun) else nil
		if found then table.insert(things, found) end
	end
	for _, side in { "Cowboy", "Sheriff" } do table.insert(things, Outfits.model(who:GetAttribute("EquippedCharacters"), side)) end
	Downloads.later(Downloads.MATCH, things)
end

-- Everyone, also who comes in later or changes something.
local function follow(who: Participants.Participant)
	getFor(who)
	for _, name in { "EquippedRevolvers", "EquippedCharacters" } do
		who:GetAttributeChangedSignal(name):Connect(function() getFor(who) end)
	end
end

function LoadingController.start()
	local round = ReplicatedStorage:WaitForChild("Round")

	-- The map is set just before everyone is put on it; someone who presses Play gets a team first.
	local function enter()
		local map = round:GetAttribute("Map")
		if type(map) == "string" and map ~= "" and me.Team and Round.state() ~= "Ended" and not armed() then toMatch(map) end
	end
	round:GetAttributeChangedSignal("Map"):Connect(enter)
	me:GetPropertyChangedSignal("Team"):Connect(function()
		if me.Team then enter() elseif armed() then toLobby() end
	end)

	-- After the winners: closed just as the time is up.
	round:GetAttributeChangedSignal("State"):Connect(function()
		due += 1
		local mine = due
		if Round.state() ~= "Ended" then return end
		task.delay((round:GetAttribute("EndsAt") :: number) - Workspace:GetServerTimeNow() - Config.FadeIn, function()
			if mine == due and me.Team then toLobby() end
		end)
	end)

	local pictures: { string } = {}
	local all = cards()
	for _, card in if all then all:GetChildren() else {} do
		local picture = card:GetAttribute("Loading") or card:GetAttribute("Icon")
		if picture then table.insert(pictures, picture) end
	end
	Downloads.whenOpen(function()
		Remotes.get("Loaded"):FireServer() -- now they can put you in a match
		LoadingScreen.keep(pictures)
		Participants.onAdded(follow)
		local screens: { any } = {}
		for _, name in { "Scoreboard", "MatchBoard", "KillEffects", "WinnerScreen" } do
			table.insert(screens, me:WaitForChild("PlayerGui"):FindFirstChild(name))
		end
		Downloads.later(Downloads.MATCH, screens)
	end)
end

return LoadingController
