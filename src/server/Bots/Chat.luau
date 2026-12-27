--!strict
-- The few words bots say (Config/BotPeople). Fixed lines only, so there is nothing to filter. The server decides who says what
-- and when; only players who may use chat themselves get to see it (Client/Controllers/BotChatController).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BotPeople = require(Shared:WaitForChild("Config"):WaitForChild("BotPeople") :: ModuleScript)
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Round = require(Shared:WaitForChild("Round") :: ModuleScript)

local Chat = {}

local random = Random.new()
local lastAt = -math.huge
local ownLastAt: { [Participants.Participant]: number } = {} -- cleared when a bot goes
local recent: { string } = {}
local mayChat: { [Player]: boolean } = {} -- cleared on leave

local function send(bot: Participants.Participant, text: string)
	for player, allowed in mayChat do
		if allowed then Remotes.get("BotChat"):FireClient(player, bot, text) end
	end
end

-- Something happened to this bot; maybe it says something about it.
function Chat.about(bot: Participants.Participant, kind: string)
	local lines, now = BotPeople.Lines[kind], os.clock()
	if not BotPeople.Chat or random:NextNumber() > lines.Chance then return end
	if now - lastAt < BotPeople.ChatGap or now - (ownLastAt[bot] or -math.huge) < BotPeople.ChatOwnGap then return end
	local fresh = {}
	for _, text in lines.Text do
		if not table.find(recent, text) then table.insert(fresh, text) end
	end
	if #fresh == 0 then return end
	local text = fresh[random:NextInteger(1, #fresh)]
	table.insert(recent, text)
	if #recent > BotPeople.ChatNoRepeat then table.remove(recent, 1) end
	lastAt, ownLastAt[bot] = now, now
	task.delay(random:NextNumber(BotPeople.Typing[1], BotPeople.Typing[2]), function()
		if bot.Parent then send(bot, text) end
	end)
end

-- Listens to a new bot's own round stats.
function Chat.watch(bot: Participants.Participant)
	bot:GetAttributeChangedSignal("RoundStreak"):Connect(function()
		if (bot:GetAttribute("RoundStreak") or 0) >= BotPeople.StreakFrom then Chat.about(bot, "Streak") end
	end)
	bot:GetAttributeChangedSignal("RoundDeaths"):Connect(function()
		if (bot:GetAttribute("RoundDeaths") or 0) > 0 then Chat.about(bot, "Died") end
	end)
end

function Chat.onState(state: Round.State, winner: string?)
	if state ~= "Playing" and state ~= "Ended" then return end
	local bots = Participants.bots()
	random:Shuffle(bots)
	for _, bot in bots do
		if state == "Playing" then
			Chat.about(bot, "Start")
		elseif winner ~= "Draw" then
			Chat.about(bot, if Participants.id(bot) == winner then "WonAlone" elseif Participants.team(bot) == winner then "Won" else "Lost")
		end
	end
end

function Chat.start()
	local function check(player: Player)
		local ok, allowed = pcall(TextChatService.CanUserChatAsync, TextChatService, player.UserId)
		if player.Parent then mayChat[player] = ok and allowed end
	end
	Players.PlayerAdded:Connect(check)
	for _, player in Players:GetPlayers() do task.spawn(check, player) end
	Participants.onRemoved(function(who)
		ownLastAt[who] = nil
		mayChat[who] = nil
	end)
end

return Chat
