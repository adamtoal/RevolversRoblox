--!strict
-- A copy of a card of the shop, without its buttons, in any frame: GiftCard.fill(holder, id). The figure of an outfit or a death stands still in it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Products") :: ModuleScript) :: any
local BuyMoment = require(script.Parent:WaitForChild("BuyMoment") :: ModuleScript) :: any

local WIDE = 1600 -- the shop as it was drawn
local OUT = { "Buy", "Gift", "Open", "Film", "Top", "Dim" }
local RIM = 0.5 -- the rim's SliceScale on a card as wide as it was drawn

local GiftCard = {}

-- Height of a card, of its width.
function GiftCard.shape(id: string): number
	local page = (Players.LocalPlayer :: any).PlayerGui.Shop.Menu.Page
	local size = page.List[id].Size
	return size.Y.Scale * page:GetAttribute("Tall") / (size.X.Scale * WIDE)
end

function GiftCard.clear(holder: any)
	local old = holder:FindFirstChild("Card")
	if old then old:Destroy() end
end

function GiftCard.fill(holder: any, id: string)
	GiftCard.clear(holder)
	local list = (Players.LocalPlayer :: any).PlayerGui.Shop.Menu.Page.List
	local card = list[id]:Clone()
	local front = list:FindFirstChild(id .. "Front") -- ShopStage.split
	if front then
		for _, object in front:GetChildren() do if object:IsA("GuiObject") then object:Clone().Parent = card end end
	end
	for _, name in OUT do
		local object = card:FindFirstChild(name)
		if object then object:Destroy() end
	end
	card.Name, card.Visible, card.UIScale.Scale = "Card", true, 1
	card.AnchorPoint, card.Position, card.Size = Vector2.zero, UDim2.new(), UDim2.fromScale(1, 1)
	card.Rim.SliceScale = RIM * holder.Size.X.Offset / (list[id].Size.X.Scale * WIDE)
	local item = Products.items[id]
	if item.tab then
		local figure = (holder.Parent :: any).Figure:Clone()
		figure.Visible, figure.Parent = true, card
		local assets = (ReplicatedStorage :: any).Assets
		BuyMoment.picture(figure, (if item.tab == "Characters" then assets.Outfits else assets.Effects.DeathEffects)[id])
		if figure.Viewport.Visible then BuyMoment.frameFigure(figure.Viewport) end
	end
	card.Parent = holder
end

return GiftCard
