--!strict
-- Text that looks like the +Stars and +XP text of a match: light at the top, a dark line through the middle.
--   Metal.dress(label, "Gold" or a rarity or a colour, glint)  again with something else: changes it. glint: a light runs over it now and then.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any

local Metal = {}

local H = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)
local LOOKS: { [string]: { Color3 } } = { -- top, middle, line, bottom
	Gold = { H("fff6c2"), H("ffd24a"), H("e58e12"), H("ffc43a") },
	Common = { H("ffffff"), H("d3dde6"), H("7f90a1"), H("bccad6") },
	Rare = { H("e2f6ff"), H("5cc8ff"), H("1b78d8"), H("4db4ff") },
	Epic = { H("f4e4ff"), H("c98bff"), H("7d34d0"), H("b36bff") },
	Legendary = { H("fff3bd"), H("ffcf45"), H("e07a06"), H("ffb52e") },
	Mythic = { H("ffe0d0"), H("ff7d5e"), H("c41f22"), H("ff5a48") },
	Secret = { H("ffffff"), H("ffe6e6"), H("c4131a"), H("ff8f94") },
}
local SAME = { "FontFace", "TextScaled", "TextSize", "TextWrapped", "TextXAlignment", "TextYAlignment", "RichText", "Text" }

local glints: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any -- label -> the light over it

local function sequence(look: { Color3 }): ColorSequence
	local K = ColorSequenceKeypoint.new
	return ColorSequence.new({ K(0, look[1]), K(0.18, look[1]), K(0.48, look[2]), K(0.54, look[3]), K(0.84, look[4]), K(1, look[4]) })
end

-- The same words in white on top; only a slanted band of them shows, and only while it runs.
local function addGlint(label: any)
	if glints[label] then return end
	local copied = label:FindFirstChild("MetalGlint") -- of a label that was cloned
	if copied then copied:Destroy() end
	local light: any = Instance.new("TextLabel")
	light.Name, light.BackgroundTransparency, light.TextColor3, light.Visible = "MetalGlint", 1, WHITE, false
	light.Size, light.ZIndex = UDim2.fromScale(1, 1), label.ZIndex + 1
	for _, property in SAME do
		light[property] = label[property]
		label:GetPropertyChangedSignal(property):Connect(function() light[property] = label[property] end)
	end
	local limit = label:FindFirstChildWhichIsA("UITextSizeConstraint")
	if limit then limit:Clone().Parent = light end
	local band = Instance.new("UIGradient")
	band.Rotation = 20
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1),
	})
	band.Parent, light.Parent = light, label
	glints[label] = light
end

function Metal.dress(label: any, look: string | Color3, glint: boolean?)
	local band = label:FindFirstChildWhichIsA("UIGradient") or Instance.new("UIGradient")
	local colors = if typeof(look) == "Color3" then { look:Lerp(WHITE, 0.6), look, look:Lerp(Color3.new(), 0.28), look:Lerp(WHITE, 0.12) } else LOOKS[look] or LOOKS.Gold
	band.Rotation, band.Color, band.Parent = 90, sequence(colors), label
	label.TextColor3 = WHITE
	if glint then addGlint(label) end
end

-- Runs the light over one label now.
function Metal.glint(label: any)
	local light = glints[label]
	if light == nil or light.Visible or GuiService.ReducedMotionEnabled then return end
	local band = light:FindFirstChildWhichIsA("UIGradient")
	band.Offset, light.Visible = Vector2.new(-0.7, 0), true
	local move = TweenService:Create(band, TweenInfo.new(Config.MetalTime, Enum.EasingStyle.Sine), { Offset = Vector2.new(0.7, 0) })
	move.Completed:Once(function() light.Visible = false end)
	move:Play()
end

task.spawn(function()
	while true do
		task.wait(Config.MetalEvery)
		for label in glints do
			if label.Parent then Metal.glint(label) end
		end
	end
end)

return Metal
