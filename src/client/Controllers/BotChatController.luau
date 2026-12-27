--!strict
-- Shows a bot's line in the chat window and as a bubble (Server/Bots/Chat).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Participants = require(Shared:WaitForChild("Participants") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript) :: any

local COLORS: { [string]: string } = { Cowboys = "#ff8f76", Sheriffs = "#7accff" }

local BotChatController = {}

function BotChatController.start()
	Remotes.get("BotChat").OnClientEvent:Connect(function(bot: Instance?, text: string)
		if bot == nil then return end
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral") :: TextChannel?
		local color = COLORS[Participants.colors(bot) or ""] or "#f3e3d3"
		if general then general:DisplaySystemMessage(`<font color="{color}">{Participants.displayName(bot)}:</font> {text}`) end
		local character = Participants.character(bot)
		local head = character and character:FindFirstChild("Head")
		if head then TextChatService:DisplayBubble(head :: BasePart, text) end
	end)
end

return BotChatController
