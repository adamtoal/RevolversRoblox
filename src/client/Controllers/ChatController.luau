--!strict
-- Keeps Roblox's own "You are now on the '...' team." out of the chat (user, 2026-12-31).
-- A message of one space is left out completely; an empty text would be ignored and the original shown.

local TextChatService = game:GetService("TextChatService")

local ChatController = {}

function ChatController.start()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		if message.Metadata ~= "Roblox.Team.Success.NowInTeam" then return nil end
		local hidden = Instance.new("TextChatMessageProperties")
		hidden.Text = " "
		return hidden
	end
end

return ChatController
