--!strict
-- Parties: up to Party.Size players who always get the same team (user, 2026-12-30). The first one in the list is the host: only they
-- invite and kick, and when they go the next one is host. A party of one is no party. Kept only while they are in this server.
-- Everyone sees them as player attributes: Party (a number, the same for all of them) and PartySpot (1 = the host).
-- Remote "Party", to the server: Invite(who), Answer(yes), Kick(player), Leave(). To a client: Asked(player, seconds), AskOver(),
--   Answered(who) = the invite to them is over, whatever they said,
--   News(kind, name, words, who, id) = something to tell (Client/Ui/PartyNews). `id` is for someone who has left the server by then.
-- Someone who accepts a Roblox invite from a player in this server lands in that player's party when they join.
-- A bot can be asked like anyone and always says no. SpawnService asks this module for teams; it never changes one itself, so a
-- party that changes during a match plays together from the next one.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Party") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local ArrivalService = require(script.Parent:WaitForChild("ArrivalService") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

type Party = { Player } -- the host first, then in the order they came
type Request = { from: Player }

local PartyService = {}

local parties: { [Player]: Party } = {} -- cleared on leave, like all of these
local requests: { [Participants.Participant]: Request } = {} -- by the one who was asked
local askedAt: { [Player]: { [string]: number } } = {} -- by the one who asked: when, for each Participants.id
local lastAt: { [Player]: number } = {}
local made = 0
local random = Random.new()
local remote: RemoteEvent

local function send(player: Player, ...: any)
	if player.Parent then remote:FireClient(player, ...) end
end

-- Tells a player something about `who`: "You are ..." or "<name> is ...". Kinds: In, Out, No, Host, Sent. `name`: when it isn't about a person.
local function news(player: Player, kind: string, who: Participants.Participant, words: string, name: string?)
	send(player, "News", kind, name or (if who == player then "You" else Participants.displayName(who)), words, who, Participants.id(who))
end

local function publish(party: Party)
	for i, player in party do
		player:SetAttribute("Party", party[1]:GetAttribute("Party"))
		player:SetAttribute("PartySpot", i)
	end
end

local function remove(player: Player)
	local party = parties[player]
	if party == nil then return end
	table.remove(party, table.find(party, player))
	parties[player] = nil
	player:SetAttribute("Party", nil)
	player:SetAttribute("PartySpot", nil)
	if #party == 1 then
		remove(party[1])
	else
		publish(party)
	end
end

-- Puts someone without a party in the one of `from`. Tells everyone; tells only the newcomer when it can't be done.
local function join(from: Player, player: Player)
	local party = parties[from] or { from }
	if #party >= Config.Size then
		news(player, "No", from, "is full", "That party")
		return
	end
	if parties[from] == nil then
		made += 1
		from:SetAttribute("Party", made)
		parties[from] = party
	end
	table.insert(party, player)
	parties[player] = party
	publish(party)
	for _, other in party do
		news(other, "In", player, if other == player then `joined {from.DisplayName}'s party` else "joined the party")
	end
end

-- Someone goes, by themselves or not. A new host is told.
local function go(player: Player, kind: string, words: string)
	local party = parties[player]
	if party == nil then return end
	local wasHost, others = party[1] == player, table.clone(party)
	table.remove(others, table.find(others, player))
	remove(player)
	for _, other in others do news(other, kind, player, words) end
	if wasHost and #others > 1 then news(others[1], "Host", others[1], "are the host now") end
end

local function endRequest(who: Participants.Participant)
	local request = requests[who]
	if request == nil then return end
	requests[who] = nil
	if not Participants.isBot(who) then send(who, "AskOver") end
	send(request.from, "Answered", who)
end

-- They said no, or nothing: not again for a while.
local function remember(from: Player, who: Participants.Participant)
	if from.Parent == nil then return end
	local mine = askedAt[from] or {}
	mine[Participants.id(who)], askedAt[from] = os.clock(), mine
end

-- Why this player can't invite this one now, or nil. With a second text it isn't about the target.
local function problem(player: Player, target: Participants.Participant): (string?, string?)
	local party = parties[player]
	if party and party[1] ~= player then return "can invite", "Only the host" end
	if party and #party >= Config.Size then return "is full", "Your party" end
	if not Participants.isBot(target) and parties[target] then
		return if parties[target] == party then "is already in your party" else "is in another party"
	end
	local character = Participants.character(target)
	if character == nil or character:GetAttribute("Armed") ~= false then return "is in a match" end
	if requests[target] then return "is busy right now" end
	if os.clock() - ((askedAt[player] or {})[Participants.id(target)] or -math.huge) < Config.AskAgain then return "was just invited" end
	return nil
end

local function onInvite(player: Player, target: unknown)
	if typeof(target) ~= "Instance" or target == player then return end
	if target.Parent ~= Participants.folder and not (target:IsA("Player") and target.Parent == Players) then return end
	local mutual = requests[player]
	if mutual and mutual.from == target and parties[player] == nil then -- they had asked first: that is a yes
		endRequest(player)
		join(mutual.from, player)
		return
	end
	local why, name = problem(player, target)
	if why then
		news(player, "No", if name then player else target, why, name)
		send(player, "Answered", target)
		return
	end
	local request: Request = { from = player }
	requests[target] = request
	local bot = Participants.isBot(target)
	if not bot then send(target :: Player, "Asked", player, Config.AskTime) end
	news(player, "Sent", target, "got your invite")
	task.delay(if bot then random:NextNumber(Config.BotAnswers[1], Config.BotAnswers[2]) else Config.AskTime, function()
		if requests[target] ~= request then return end
		remember(player, target)
		endRequest(target)
		news(player, "Out", target, if bot then "doesn't want to join now" else "didn't answer")
	end)
end

local function onAnswer(player: Player, yes: unknown)
	local request = requests[player]
	if request == nil then return end
	endRequest(player)
	local from = request.from
	if yes ~= true then
		remember(from, player)
		news(from, "Out", player, "doesn't want to join now")
	elseif from.Parent ~= Players or parties[from] and parties[from][1] ~= from then -- they are in someone else's by now
		news(player, "No", from, "is gone", "That party")
	elseif parties[player] == nil then
		join(from, player)
	end
end

local function onKick(player: Player, target: unknown)
	local party = parties[player]
	if party == nil or party[1] ~= player or target == player then return end
	local at = table.find(party, target :: any)
	if at == nil then return end
	local out = party[at]
	go(out, "No", "was kicked")
	news(out, "No", out, "were kicked from the party")
end

local function onRemote(player: Player, action: unknown, value: unknown)
	local now = os.clock()
	if now - (lastAt[player] or -math.huge) < Config.RequestGap then return end
	lastAt[player] = now
	if action == "Invite" then
		onInvite(player, value)
	elseif action == "Answer" then
		onAnswer(player, value)
	elseif action == "Kick" then
		onKick(player, value)
	elseif action == "Leave" and parties[player] then
		go(player, "Out", "left the party")
		news(player, "Out", player, "left the party")
	end
end

---------------------------------------------------------------- teams (SpawnService)

-- These players in groups that belong together; someone without a party is a group of one.
function PartyService.groups(players: { Player }): { { Player } }
	local groups, byParty: { [Party]: { Player } } = {}, {}
	for _, player in players do
		local party = parties[player]
		local group = if party then byParty[party] else nil
		if group then
			table.insert(group, player)
		else
			local new = { player }
			table.insert(groups, new)
			if party then byParty[party] = new end
		end
	end
	return groups
end

-- A team for every player: groups stay whole, then as even as possible, then as few changes as possible (none when it is
-- already right, so it can run every frame). Tries every split: at most 2^MaxPlayers.
function PartyService.sides(groups: { { Player } }, current: { [Player]: string }): { [Player]: string }
	local best, bestCost = 0, math.huge
	for split = 0, 2 ^ #groups - 1 do
		local difference, moved = 0, 0
		for i, group in groups do
			local cowboys = bit32.extract(split, i - 1) == 1
			difference += if cowboys then #group else -#group
			for _, player in group do
				if current[player] and current[player] ~= (if cowboys then "Cowboys" else "Sheriffs") then moved += 1 end
			end
		end
		local cost = math.abs(difference) * 100 + moved + random:NextNumber() / 2 -- a coin flip between equals
		if cost < bestCost then best, bestCost = split, cost end
	end
	local sides = {}
	for i, group in groups do
		for _, player in group do sides[player] = if bit32.extract(best, i - 1) == 1 then "Cowboys" else "Sheriffs" end
	end
	return sides
end

-- The team this player's party is on in the running match, or nil.
function PartyService.team(player: Player): string?
	for _, other in parties[player] or {} do
		if other ~= player and other.Team then return other.Team.Name end
	end
	return nil
end

-- Who invited them can arrive a few seconds after they do.
local function onPlayer(player: Player)
	for _ = 1, Config.InviteLinkTries do
		local id = ArrivalService.invitedBy(player)
		if id then
			local from = Players:GetPlayerByUserId(id)
			if from and from ~= player and parties[player] == nil then join(from, player) end
			return
		end
		task.wait(1)
		if player.Parent == nil then return end
	end
end

function PartyService.start()
	remote = Remotes.get("Party")
	remote.OnServerEvent:Connect(onRemote)
	Players.PlayerAdded:Connect(onPlayer)
	Participants.onRemoved(function(who)
		endRequest(who)
		if Participants.isBot(who) then return end
		go(who, "Out", "left the game")
		askedAt[who], lastAt[who] = nil, nil
		for asked, request in table.clone(requests) do
			if request.from == who then endRequest(asked) end
		end
	end)
	for _, player in Players:GetPlayers() do task.spawn(onPlayer, player) end
end

return PartyService
