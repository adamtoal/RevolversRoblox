--!strict
-- What a skin looks like on a card, everywhere in the cases screens: its name, picture and rarity colours.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaseOdds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CaseOdds") :: ModuleScript) :: any

local CaseCards = {}

CaseCards.ORDER = { "Mythic", "Legendary", "Epic", "Rare", "Common" } -- best first

local COLORS: { [string]: { Color3 } } = { -- light, middle, dark; the same as in the Loadout menu
	Common = { Color3.fromHex("b9c6d2"), Color3.fromHex("7f90a1"), Color3.fromHex("4d5b69") },
	Rare = { Color3.fromHex("5cc8ff"), Color3.fromHex("1b86ea"), Color3.fromHex("0b4a9c") },
	Epic = { Color3.fromHex("c98bff"), Color3.fromHex("8a3be0"), Color3.fromHex("4a1690") },
	Legendary = { Color3.fromHex("ffd257"), Color3.fromHex("f59a0c"), Color3.fromHex("a34d00") },
	Mythic = { Color3.fromHex("ff7d5e"), Color3.fromHex("dd2a2a"), Color3.fromHex("7d0d18") },
	Secret = { Color3.fromHex("ffffff"), Color3.fromHex("ffd9d9"), Color3.fromHex("c4131a") },
}

function CaseCards.colors(rarity: string): { Color3 }
	return COLORS[rarity] or COLORS.Common
end

function CaseCards.gradient(rarity: string): ColorSequence
	local c = CaseCards.colors(rarity)
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, c[1]), ColorSequenceKeypoint.new(0.62, c[2]), ColorSequenceKeypoint.new(1, c[3]) })
end

function CaseCards.model(skin: string): Model
	return (ReplicatedStorage :: any).Assets.Revolvers[skin]
end

function CaseCards.name(skin: string): string
	return (CaseCards.model(skin):GetAttribute("DisplayName") or skin) :: string
end

-- Fills in a copy of Templates.Card or Templates.SkinCard.
function CaseCards.dress(card: any, skin: string)
	local rarity = CaseOdds.rarity(skin) or "Common"
	card.UIGradient.Color = CaseCards.gradient(rarity)
	card.Label.Text = CaseCards.name(skin)
	card.Icon.Image = CaseCards.model(skin):GetAttribute("Icon") or ""
	local line = card:FindFirstChild("Rarity")
	if line then line.Text, line.TextColor3 = rarity, CaseCards.colors(rarity)[1]:Lerp(Color3.new(1, 1, 1), 0.55) end
end

return CaseCards
