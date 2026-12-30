--!strict
-- What happens in a party, told one thing at a time (user, 2026-12-30): a speech bubble over the person's spot in the saloon; in a match,
-- or while a menu covers the spots, a wooden card from the top. Drives the hand-built StarterGui.PartyNews.
--   PartyNews.show(kind, name, words, who)   PartyNews.start(where): where(who) = the spot to point at, or nil, and whether the spots can be seen

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local inLobby = require(script.Parent:WaitForChild("InLobby") :: ModuleScript) :: any
local portrait = require(script.Parent:WaitForChild("Portrait") :: ModuleScript) :: any
local UiSounds = require(script.Parent:WaitForChild("UiSounds") :: ModuleScript) :: any

local STAY, SHORT = 2.8, 1.5 -- seconds; the short one when more is waiting
local IN, OUT = 0.38, 0.22
local MOST = 4 -- waiting; older ones are skipped
local TEXT = 0.27 -- of the bubble's height, like the numbers below
local SIDES = 0.75 -- left and right of the text together
local RISE = 0.35 -- how far the bubble comes up
local GAP = 0.14 -- between the bubble and the spot: room for the host's crown
local HIDDEN = -0.2 -- of the screen: where the card waits
local IN_MATCH = 0.135 -- where it goes in a match: under the score
local UNDER = { 0.31, 0.545 } -- where it goes when one invite is up, or two

-- The words' colour on the card and in the bubble. The card has a badge for the kinds in its Badges.
local KINDS: { [string]: { Card: Color3, Bubble: string } } = {
	In = { Card = Color3.fromHex("c9ff9b"), Bubble = "2f8f12" },
	Out = { Card = Color3.fromHex("ffe6b8"), Bubble = "8a6238" },
	No = { Card = Color3.fromHex("ffb3a6"), Bubble = "c9202a" },
	Host = { Card = Color3.fromHex("ffd658"), Bubble = "b86f00" },
	Sent = { Card = Color3.fromHex("ffe6b8"), Bubble = "8a6238" },
}

type News = { kind: string, name: string, words: string, who: Instance? }

local PartyNews = {}

local gui: any, card: any, bubble: any
local waiting: { News } = {}
local now: News? = nil
local since = 0 -- when it came
local leaving: number? = nil -- when it began to go
local home: UDim2
local find: (who: Instance?) -> (GuiObject?, boolean)

local function escape(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function begin(news: News)
	now, since, leaving = news, os.clock(), nil
	local kind = KINDS[news.kind] or KINDS.Out
	card.Label.Text, card.Text.Text, card.Text.TextColor3 = news.name, news.words, kind.Card
	for _, badge in card.Badges:GetChildren() do badge.Visible = badge.Name == news.kind end
	bubble.Label.Text = `{escape(news.name)} <font color="#{kind.Bubble}">{escape(news.words)}</font>`
	if news.who then portrait(card.Portrait.View, news.who, true) else card.Portrait.View.Picture:ClearAllChildren() end
	UiSounds.play("PartyNews")
end

function PartyNews.show(kind: string, name: string, words: string, who: Instance?)
	local news = { kind = kind, name = name, words = words, who = who }
	if now and leaving == nil and now.name == name and now.words == words then
		since = os.clock() - IN -- the same again: it only stays longer
		return
	end
	table.insert(waiting, news)
	if #waiting > MOST then table.remove(waiting, 1) end
end

local function step()
	if now == nil then
		local first = table.remove(waiting, 1)
		if first == nil then return end
		begin(first)
	end
	local time = os.clock()
	if leaving == nil and time - since > IN + (if #waiting > 0 then SHORT else STAY) then leaving = time end
	if leaving and time - leaving > OUT then
		now, card.Visible, bubble.Visible = nil, false, false
		return
	end
	local shown = TweenService:GetValue(math.min((time - since) / IN, 1), Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local gone = if leaving then TweenService:GetValue((time - leaving) / OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.In) else 0

	local spot, inSaloon = find((now :: News).who)
	card.Visible, bubble.Visible = not inSaloon, inSaloon
	if inSaloon then
		local size = bubble.AbsoluteSize
		bubble.Label.TextSize = size.Y * TEXT
		bubble.Size = UDim2.new(0, bubble.Label.TextBounds.X + size.Y * SIDES, bubble.Size.Y.Scale, 0)
		bubble.Body.Size = UDim2.new(1, -size.Y / 3, bubble.Body.Size.Y.Scale, 0)
		bubble.Tail.Visible, bubble.TailEdge.Visible = spot ~= nil, spot ~= nil
		local over = (spot or (gui.Parent :: any).Hud.Root.PlayRow) :: GuiObject
		local at = over.AbsolutePosition - gui.AbsolutePosition
		bubble.Position = UDim2.fromOffset(at.X + over.AbsoluteSize.X / 2, at.Y - size.Y * (GAP - RISE * (1 - shown + gone / 2)))
		bubble.GroupTransparency = 1 - math.clamp((time - since) / (IN / 2), 0, 1) * (1 - gone)
	else
		local up = 0
		for _, name in { "PartyAsk", "TradeAsk" } do
			if (gui.Parent :: any)[name].Canvas.Board.Visible then up += 1 end
		end
		local y = if up > 0 then UNDER[up] elseif inLobby() then home.Y.Scale else IN_MATCH
		card.Position = UDim2.fromScale(home.X.Scale, HIDDEN + (y - HIDDEN) * shown * (1 - gone))
	end
end

function PartyNews.start(where: (who: Instance?) -> (GuiObject?, boolean))
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui, find = playerGui:WaitForChild("PartyNews"), where
	card, bubble = gui:WaitForChild("Canvas"):WaitForChild("Card"), gui:WaitForChild("Bubble")
	home = card.Position
	RunService.PreRender:Connect(step)
end

return PartyNews
