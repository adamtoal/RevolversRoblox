--!strict
-- One ViewportFrame for all the figures of a shop section. Roblox redraws only one or two ViewportFrames per frame, still ones included,
-- so one per card made the acts run at a fraction of the frame rate; a single one is redrawn every frame.
-- It lies between the cards and their fronts (name, rarity, rim, button), so a card is split in two when the shop starts.

local FIELD_OF_VIEW = 11 -- small, so figures at the sides aren't seen from the side
local CARD_VIEW = 24 -- the field of view the acts were made for
local MARGIN = 0.012 -- of the page's height, above and below the cards, for cards that are still arriving
local LEAP, LEAP_UP, LEAP_OUT = 0.13, 0.03, 0.1 -- how much bigger and higher a figure gets when it leaps out of its card, and how far over the edge it may be
local AWAY = CFrame.new(0, -500, 0)

local FOCAL = 0.5 / math.tan(math.rad(FIELD_OF_VIEW / 2))
local FRONT = { "Buy", "Gift", "Top", "ItemName", "Rarity", "Rim", "Teams" }

local ShopStage = { AWAY = AWAY }

export type Stage = { frame: any, world: WorldModel, on: boolean }
-- move: from the card's own world to the stage. The rest: the card's picture, in pixels from the middle of the stage.
export type Spot = { move: CFrame, focal: number, left: number, right: number, top: number, bottom: number }

function ShopStage.new(cards: { any }): Stage
	-- No bigger than the cards: Roblox draws a large ViewportFrame at a lower resolution.
	local top, bottom, left, right = math.huge, 0, math.huge, 0
	for _, card in cards do
		local at, size = card.Position, card.Size
		top, bottom = math.min(top, at.Y.Scale), math.max(bottom, at.Y.Scale + size.Y.Scale)
		left, right = math.min(left, at.X.Scale), math.max(right, at.X.Scale + size.X.Scale)
	end
	local under = MARGIN
	if cards[1]:GetAttribute("CutBelow") then -- a card on its own whose ground would hang out below it: the picture ends at its floor
		local scene = cards[1].Scene
		bottom, under = cards[1].Position.Y.Scale + cards[1].Size.Y.Scale * (scene.Position.Y.Scale + scene.Size.Y.Scale), 0
	end
	local frame = cards[1].Film:Clone()
	frame.Name, frame.ZIndex, frame.Visible = "Stage", 2, false
	frame.Position, frame.Size = UDim2.fromScale(left, top - MARGIN), UDim2.fromScale(right - left, bottom - top + MARGIN + under)
	local world = Instance.new("WorldModel")
	world.Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView, camera.CFrame, camera.Parent = FIELD_OF_VIEW, CFrame.identity, frame
	frame.CurrentCamera = camera
	frame.Parent = cards[1].Parent
	return { frame = frame, world = world, on = false }
end

-- Moves everything that belongs in front of the figure to a frame of its own, which has to follow the card.
function ShopStage.split(card: any): any
	local front = Instance.new("Frame")
	front.Name, front.BackgroundTransparency, front.ZIndex = card.Name .. "Front", 1, 3
	front.AnchorPoint, front.Position, front.Size = card.AnchorPoint, card.Position, card.Size
	card.UIScale:Clone().Parent = front
	for _, name in FRONT do
		local object = card:FindFirstChild(name)
		if object then object.Parent = front end
	end
	local near = card.Scene.Front -- what floats in front of the figure
	near.Position, near.Size, near.ClipsDescendants, near.Parent = card.Scene.Position, card.Scene.Size, true, front
	card.Film.Visible = false -- only says where the figure goes
	front.Parent = card.Parent
	return front
end

-- eye: the card's own camera. high: studs that fit in its picture from top to bottom. leap: 0, or up to 1 out of its card.
function ShopStage.spot(stage: Stage, film: GuiObject, eye: CFrame, high: number, leap: number): Spot
	local all, size = stage.frame.AbsoluteSize, film.AbsoluteSize
	local focal = FOCAL * math.max(all.Y, 1)
	local middle = film.AbsolutePosition + size / 2 - stage.frame.AbsolutePosition - all / 2 - Vector2.new(0, size.Y * LEAP_UP * leap)
	local more = size * LEAP_OUT * leap
	local away = focal * high / math.max(size.Y, 1) / (1 + LEAP * leap)
	local distance = high / 2 / math.tan(math.rad(CARD_VIEW / 2))
	return {
		move = CFrame.new(middle.X * away / focal, -middle.Y * away / focal, distance - away) * eye:Inverse(),
		focal = focal, left = middle.X - size.X / 2 - more.X, right = middle.X + size.X / 2 + more.X, top = middle.Y - size.Y * 0.46 - more.Y, bottom = middle.Y + size.Y / 2,
	}
end

-- Where a part goes on the stage; out of sight once it leaves its card.
function ShopStage.put(spot: Spot, frame: CFrame): CFrame
	local on = spot.move * frame
	local k = spot.focal / math.max(-on.Z, 1)
	local x, y = on.X * k, -on.Y * k
	return if x < spot.left or x > spot.right or y < spot.top or y > spot.bottom then AWAY else on
end

return ShopStage
