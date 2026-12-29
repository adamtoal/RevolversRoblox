--!strict
-- The medal case (UI: adamtoal): every medal and how often you earned it. Drives the hand-built StarterGui.MedalCase; the look lives there.
-- Only shows them: ProgressService keeps the counts (player attribute Medals, in the order of Config/Medals.List). Opened from the lobby HUD.
-- A medal you don't have yet is a dark shape with a "?"; pointing at it tells how to get it, not what it is called.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent
local Medals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Medals") :: ModuleScript) :: any
local buttonFx = require(Client:WaitForChild("Ui"):WaitForChild("ButtonFx") :: ModuleScript) :: any
local lobbyScreen = require(Client.Ui:WaitForChild("LobbyScreen") :: ModuleScript) :: any

local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad)
local POP, POP_STEP = 0.35, 0.025 -- seconds a medal takes to pop up, and from one to the next
local HOVER = 1.12
local MISSING = 0.45 -- see-through part of a medal's dark shape
local HAVE, NOT_YET = Color3.fromHex("ffd658"), Color3.fromHex("b99a7c")

local MedalCaseController = {}

local player = Players.LocalPlayer
local gui: any, board: any
local open: () -> boolean
local cells: { any } = {} -- in the order of Medals.List
local counts: { number } = {}
local pointed: number? = nil

local function explain()
	local i = pointed
	if i == nil then
		board.Info.Label.Text = "Point at a medal to see how to earn it"
		return
	end
	local medal = Medals.List[i]
	board.Info.Label.Text = `<font color="#ffd658">{if counts[i] > 0 then medal.Name .. ":" else "?"}</font>  {medal.How}`
end

-- How many different medals the player has.
function MedalCaseController.found(): number
	local found = 0
	for part in tostring(player:GetAttribute("Medals") or ""):gmatch("%d+") do if part ~= "0" then found += 1 end end
	return found
end

local function draw()
	table.clear(counts)
	for part in tostring(player:GetAttribute("Medals") or ""):gmatch("%d+") do table.insert(counts, tonumber(part) :: number) end
	for i, cell in cells do
		counts[i] = counts[i] or 0
		local have = counts[i] > 0
		cell.Icon.ImageColor3 = if have then Color3.new(1, 1, 1) else Color3.new()
		cell.Icon.ImageTransparency = if have then 0 else MISSING
		cell.Count.Text, cell.Count.TextColor3 = if have then `x{counts[i]}` else "?", if have then HAVE else NOT_YET
	end
	board.Found.Text = `{MedalCaseController.found()} of {#cells} found`
	explain()
end

function MedalCaseController.open()
	if player:GetAttribute("Medals") == nil or not open() then return end
	pointed = nil
	draw()
	if GuiService.ReducedMotionEnabled then return end
	for i, cell in cells do
		cell.Icon.UIScale.Scale = 0
		TweenService:Create(cell.Icon.UIScale, TweenInfo.new(POP, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, (#cells - i) * POP_STEP), { Scale = 1 }):Play()
	end
end

local function build()
	local template = gui.Templates.Medal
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

function MedalCaseController.start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("MedalCase")
	board = gui:WaitForChild("Canvas"):WaitForChild("Board")
	gui:WaitForChild("Templates"):WaitForChild("Medal")
	build()
	local close
	open, close = lobbyScreen(gui, cells[#cells])
	buttonFx(board.Close, close)
	player:GetAttributeChangedSignal("Medals"):Connect(function() if gui.Enabled then draw() end end)
end

return MedalCaseController
