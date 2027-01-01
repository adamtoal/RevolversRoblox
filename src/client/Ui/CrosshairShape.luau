--!strict
-- Draws the crosshair the player made in the Settings menu: for aiming, and bigger in the menu. Everything hangs on the middle of `parent`.
-- CrosshairShape(parent) gives a draw function: draw(extraGap) also picks up changed settings. Bigger: a UIScale in the parent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Settings") :: ModuleScript) :: any
local PlayerSettings = require(script.Parent:WaitForChild("PlayerSettings") :: ModuleScript) :: any

local DARK, DARK_SEE = Color3.new(0, 0, 0), 0.3 -- the outline
local DOT_SHARE = 0.6 -- the Dot shape: how wide, of the length

local function newPart(parent: Instance, round: boolean): any
	local part = Instance.new("Frame")
	part.AnchorPoint, part.BorderSizePixel = Vector2.new(0.5, 0.5), 0
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Transparency, stroke.Parent = DARK, DARK_SEE, part
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = UDim.new(0.5, 0), part
	end
	part.Parent = parent
	return part
end

return function(parent: GuiObject): (number) -> ()
	local bars = { newPart(parent, false), newPart(parent, false), newPart(parent, false), newPart(parent, false) }
	local dot, round = newPart(parent, false), newPart(parent, true)
	local edge, ring = newPart(parent, true), newPart(parent, true) -- the circle: a dark line under a coloured one
	edge.BackgroundTransparency, ring.BackgroundTransparency = 1, 1
	ring.ZIndex, dot.ZIndex = 2, 2
	ring.UIStroke.Transparency = 0

	return function(extraGap: number)
		local shape = Settings.CrosshairShapes[PlayerSettings.get("CrosshairShape")]
		local color = Color3.fromHex(Settings.CrosshairColors[PlayerSettings.get("Crosshair")])
		local length, thick = PlayerSettings.get("CrosshairSize"), PlayerSettings.get("CrosshairThickness")
		local gap, line = PlayerSettings.get("CrosshairGap") + extraGap, PlayerSettings.get("CrosshairOutline")
		for _, part in { bars[1], bars[2], bars[3], bars[4], dot, round } do
			part.BackgroundColor3, part.UIStroke.Enabled = color, line
		end

		local lines = shape == "Cross" or shape == "Open"
		local offset = gap + length / 2
		for i, bar in bars do
			local flat, way = i <= 2, if i % 2 == 0 then 1 else -1
			bar.Visible = lines
			bar.Size = if flat then UDim2.fromOffset(length, thick) else UDim2.fromOffset(thick, length)
			bar.Position = if flat then UDim2.fromOffset(offset * way, 0) else UDim2.fromOffset(0, offset * way)
		end
		dot.Visible, dot.Size = shape == "Cross" or shape == "Circle", UDim2.fromOffset(thick, thick)
		round.Visible = shape == "Dot"
		local wide = length * DOT_SHARE + thick + extraGap / 2
		round.Size = UDim2.fromOffset(wide, wide)

		ring.Visible, edge.Visible = shape == "Circle", shape == "Circle" and line
		local across = 2 * (length + gap) -- of the inside
		ring.Size, ring.UIStroke.Color, ring.UIStroke.Thickness = UDim2.fromOffset(across, across), color, thick
		edge.Size, edge.UIStroke.Thickness = UDim2.fromOffset(across - 2, across - 2), thick + 2
	end
end
