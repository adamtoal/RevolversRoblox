--!strict
-- The medal case (UI: adamtoal): every medal and how often you earned it. Drawn on the Challenges page (Ui/ChallengesPage).
-- Only shows them: ProgressService keeps the counts (player attribute Medals, in the order of Config/Medals.List).
-- A medal you don't have yet is a dark shape with a "?"; pointing at it tells how to get it, not what it is called.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Medals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any

local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad)
local HOVER = 1.12
local MISSING = 0.45 -- see-through part of a medal's dark shape
local HAVE, NOT_YET = Color3.fromHex("ffd658"), Color3.fromHex("b99a7c")

local MedalCaseController = {}

local player = Players.LocalPlayer
local cells: { any } = {} -- in the order of Medals.List
local info: any, idle: () -> string -- idle: what info says while nothing is pointed at
local counts: { number } = {}
local pointed: number? = nil

local function explain()
	local i = pointed
	info.Text = if i then `<font color="#ffd658">{if (counts[i] or 0) > 0 then Medals.List[i].Name .. ":" else "?"}</font>  {Medals.List[i].How}` else idle()
end

-- How many different medals the player has: "5 of 14".
function MedalCaseController.found(): string
	local found = 0
	for part in tostring(player:GetAttribute("Medals") or ""):gmatch("%d+") do if part ~= "0" then found += 1 end end
	return `{found} of {#Medals.List}`
end

function MedalCaseController.draw()
	table.clear(counts)
	for part in tostring(player:GetAttribute("Medals") or ""):gmatch("%d+") do table.insert(counts, tonumber(part) :: number) end
	for i, cell in cells do
		counts[i] = counts[i] or 0
		local have = counts[i] > 0
		cell.Icon.ImageColor3 = if have then Color3.new(1, 1, 1) else Color3.new()
		cell.Icon.ImageTransparency = if have then 0 else MISSING
		cell.Count.Text, cell.Count.TextColor3 = if have then `x{counts[i]}` else "?", if have then HAVE else NOT_YET
	end
	explain()
end

-- Puts every medal on a board; call it before draw.
function MedalCaseController.attach(board: any, template: any, newInfo: any, newIdle: () -> string)
	info, idle = newInfo, newIdle
	local across, step = template:GetAttribute("Across") :: number, template:GetAttribute("Step") :: Vector2
	for i, medal in Medals.List do
		local cell = template:Clone()
		local place = #Medals.List - i -- the rarest last
		cell.Name, cell.Visible, cell.LayoutOrder = medal.Id, true, place
		cell.Position += UDim2.fromScale(place % across * step.X, place // across * step.Y)
		cell.Icon.Image = medal.Image
		local function point(on: boolean): () -> ()
			return function()
				if on then pointed = i elseif pointed == i then pointed = nil end
				TweenService:Create(cell.Icon.UIScale, QUICK, { Scale = if on then HOVER else 1 }):Play()
				explain()
			end
		end
		cell.MouseEnter:Connect(point(true))
		cell.MouseLeave:Connect(point(false))
		cell.SelectionGained:Connect(point(true))
		cell.SelectionLost:Connect(point(false))
		cell.Activated:Connect(point(true)) -- a tap
		cell.Parent = board
		cells[i] = cell
	end
end

return MedalCaseController
