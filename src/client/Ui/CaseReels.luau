--!strict
-- Several cases at once (StarterGui.Cases.Reels): one reel per case, side by side, stopping one after another. Quick and simple on
-- purpose; the big openings are for a single case (CaseOpenings). Only shows what the server already saved.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local CaseCards = require(script.Parent:WaitForChild("CaseCards") :: ModuleScript) :: any
local CaseSounds = require(script.Parent:WaitForChild("CaseSounds") :: ModuleScript) :: any

local SPIN = 1.9 -- seconds until the first reel stops
local LATER = 0.22 -- seconds between reels
local CARDS = 18 -- that go past on each reel
local FIRST = 2 -- cards already past when it starts
local FADE = 3.4 -- how gently they slow down
local REEL = Vector2.new(256, 566) -- pixels of a 1600 x 900 screen, like everything below
local BETWEEN, FRAME = 18, 22
local STEP, MIDDLE = 192, 195 -- from one card to the next; top of the card on the line
local CARD = Vector2.new(232, 176)
local POWER: { [string]: number } = { Epic = 0.9, Legendary = 1.3, Mythic = 1.6 } -- how big the last moment is; others have none

local CaseReels = {}

local reels: any, canvas: any, templates: any

function CaseReels.show(on: boolean)
	reels.Visible = on
	if not on then canvas.Box.List:ClearAllChildren() end
end

local function newCard(skin: string, y: number): any
	local card = templates.Card:Clone()
	card.Visible, card.Active, card.Selectable = true, false, false
	CaseCards.dress(card, skin)
	card.Position, card.Size = UDim2.fromScale((REEL.X - CARD.X) / 2 / REEL.X, y / REEL.Y), UDim2.fromScale(CARD.X / REEL.X, CARD.Y / REEL.Y)
	return card
end

local function best(openings: { any }): string
	for _, rarity in CaseCards.ORDER do
		for _, opening in openings do
			if opening.rarity == rarity then return rarity end
		end
	end
	return "Common"
end

-- Plays them all and returns when the last one has stopped. skipped: the player doesn't want to wait.
-- landed: called with the best rarity and its power, if it deserves a moment.
function CaseReels.play(caseName: string, openings: { any }, anySkin: () -> string, skipped: () -> boolean, landed: (string, number) -> ())
	local count, box, line = #openings, canvas.Box, canvas.Line
	local wide = count * REEL.X + (count - 1) * BETWEEN + 2 * FRAME
	box.List:ClearAllChildren()
	box.Size, line.Size = UDim2.fromScale(wide / 1600, box.Size.Y.Scale), UDim2.fromScale((wide + 12) / 1600, line.Size.Y.Scale)
	line.Visible, canvas.Skip.Visible, canvas.Again.Visible, canvas.Done.Visible = true, true, false, false
	canvas.Title.Text = `Opening {count} × {caseName} Case`

	local top, tall = best(openings), box.Size.Y.Scale * 900
	local made: { { frame: any, stopped: boolean, last: number } } = {}
	for i, opening in openings do
		local reel = templates.Reel:Clone()
		reel.Position = UDim2.fromScale((FRAME + (i - 1) * (REEL.X + BETWEEN)) / wide, (tall - REEL.Y) / 2 / tall)
		reel.Size, reel.Visible = UDim2.fromScale(REEL.X / wide, REEL.Y / tall), true
		for n = 0, CARDS + 1 do
			newCard(if n == CARDS then opening.skin else anySkin(), MIDDLE - n * STEP).Parent = reel.Strip
		end
		reel.Strip.Position = UDim2.fromScale(0, FIRST * STEP / REEL.Y)
		reel.Parent = box.List
		table.insert(made, { frame = reel, stopped = false, last = FIRST })
	end

	local function stop(i: number)
		local reel, opening = made[i].frame, openings[i]
		made[i].stopped = true
		reel.Strip.Position = UDim2.fromScale(0, CARDS * STEP / REEL.Y)
		reel.Top.Visible, reel.Bottom.Visible = false, false
		for _, card in reel.Strip:GetChildren() do card.Hot.BackgroundColor3, card.Hot.BackgroundTransparency = Color3.new(0, 0, 0), 0.35 end
		local won = newCard(opening.skin, MIDDLE)
		won.Name, won.ZIndex, won.Ring.Visible = "Won", 6, true
		won.Position += UDim2.fromScale(won.Size.X.Scale / 2, won.Size.Y.Scale / 2)
		won.AnchorPoint = Vector2.new(0.5, 0.5)
		local scale = Instance.new("UIScale")
		scale.Scale, scale.Parent = 0.88, won
		won.Parent = reel
		reel.New.Visible, reel.Duplicate.Visible = not opening.duplicate, opening.duplicate
		reel.Duplicate.Label.Text = "x" .. opening.copies
		if opening.rarity == top and (POWER[top] or 0) > 1 then reel.Glow.Color, reel.Glow.Enabled = CaseCards.colors(top)[1], true end
		task.spawn(function() -- a small bounce
			local began = os.clock()
			while won.Parent do
				local u = math.min(1, (os.clock() - began) / 0.28)
				scale.Scale = 0.88 + 0.12 * (1 + 2.7 * (u - 1) ^ 3 + 1.7 * (u - 1) ^ 2)
				if u >= 1 then break end
				RunService.PreRender:Wait()
			end
		end)
	end

	local began, left = os.clock(), count
	while left > 0 do
		RunService.PreRender:Wait()
		local all, ticked, thud = skipped() or GuiService.ReducedMotionEnabled, false, false
		for i, reel in made do
			if reel.stopped then continue end
			local u = if all then 1 else math.min(1, (os.clock() - began) / (SPIN + (i - 1) * LATER))
			local p = FIRST + (CARDS - FIRST) * (1 - (1 - u) ^ FADE)
			if u >= 1 then
				stop(i)
				left -= 1
				thud = true
				continue
			end
			reel.frame.Strip.Position = UDim2.fromScale(0, p * STEP / REEL.Y)
			if not ticked then -- one reel is heard, not five
				ticked = true
				if math.floor(p) > reel.last then CaseSounds.tick() end
			end
			reel.last = math.floor(p)
		end
		if thud then CaseSounds.play("Land", 1 + 0.04 * (count - left), 0.7) end
	end
	line.Visible, canvas.Skip.Visible, canvas.Done.Visible = false, false, true
	canvas.Title.Text = `{caseName} Case × {count}`
	if POWER[top] then landed(top, POWER[top]) end
end

-- "Open x5 again" next to Done, when there are enough cases left.
function CaseReels.offerAgain(count: number, enough: boolean)
	canvas.Again.Visible, canvas.Again.Top.Label.Text = enough, `Open ×{count} again`
	canvas.Done.Position = UDim2.fromScale((if enough then 852 else 700) / 1600, canvas.Done.Position.Y.Scale)
end

function CaseReels.build(gui: any)
	reels, templates = gui.Reels, gui.Templates
	canvas = reels.Canvas
end

return CaseReels
