--!strict
-- What your kills paid, next to the crosshair: Stars and XP slam in. Another kill while they are still there adds to them:
-- they shake, the numbers run up, and they stay longer. The XP takes the colour of your killstreak.
-- In the Bounty mode what it added to your bounty stands over them.
-- Drives StarterGui.KillEffects.Reward. Only shows it: ProgressService pays the same amounts (Shared/KillPay).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KillPay = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KillPay") :: ModuleScript) :: any
local Bounty = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bounty") :: ModuleScript)
local Bounties = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Bounty") :: ModuleScript)
local Metal = require(script.Parent:WaitForChild("Metal") :: ModuleScript) :: any

local GAP, ROOM = 0.057, 0.25 -- from the crosshair to the text, and the width it needs, in screen heights
local AT, STEP, SLAM = 0.1, 0.09, 0.19 -- seconds: Stars land, then XP; how long each takes
local HOLD, FADE, RISE = 1.5, 0.32, 0.019 -- seconds after the last kill, seconds, screen heights
local COUNT = 0.16 -- seconds the numbers take to run up
local SHAKE, SHAKES, FAR, TURN, SWELL = 0.34, 26, 0.009, 5, 0.22 -- seconds, per second, screen heights, degrees, how much bigger
local COLORS = { Color3.fromHex("2f86ff"), Color3.fromHex("b45cff"), Color3.fromHex("14e8b4"), Color3.fromHex("ff3a30") } -- XP from 5, 10, 15 and 20 in a row; the last one stays

local KillReward = {}

local gui: any, reward: any, scale: UIScale
local plain: ColorSequence -- the green it was built with
local step: RBXScriptConnection?
local spot = Vector2.zero
local xp, stars, xpBefore, starsBefore = 0, 0, 0, 0
local cash, cashBefore = 0, 0
local startedAt, addedAt = 0, 0

local function out(x: number): number
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end

local function write(line: any, text: string)
	line.Label.Text, line.Shadow.Text = text, text
end

function KillReward.hide()
	if step then step:Disconnect() end
	step = nil
	reward.Visible = false
end

local function draw()
	local now = os.clock()
	local since = now - addedAt
	if since >= HOLD + FADE then return KillReward.hide() end
	local again = addedAt > startedAt
	local screen = gui.Glow.AbsoluteSize

	for i, line in if cash > 0 then { reward.Cash, reward.Stars, reward.XP } else { reward.Stars, reward.XP } do -- each slams in from big
		local u = (now - startedAt - AT - (i - 1) * STEP) / SLAM
		line.Visible = u > 0
		line.UIScale.Scale = if u < 0.6 then 1.9 - 0.97 * math.max(u, 0) / 0.6 else 0.93 + 0.07 * math.min((u - 0.6) / 0.4, 1)
	end
	local run = out(since / COUNT)
	write(reward.Stars, `+{math.round(starsBefore + (stars - starsBefore) * run)}`)
	write(reward.XP, `+{math.round(xpBefore + (xp - xpBefore) * run)} XP`)
	if cash > 0 then write(reward.Cash, `+{Bounty.text(cashBefore + (cash - cashBefore) * run)}`) end
	local label = reward.Stars.Label -- the coin stands right after the number, whatever its length
	reward.Stars.Coin.Position = UDim2.fromScale(label.TextBounds.X / math.max(label.AbsoluteSize.X, 1) + 0.03, 0.5)

	local left = if again then math.max(1 - since / SHAKE, 0) ^ 1.5 else 0 -- of the shake
	local still = GuiService.ReducedMotionEnabled
	local wave = if still then 0 else math.sin(since * SHAKES * 2 * math.pi) * left
	local wave2 = if still then 0 else math.cos(since * SHAKES * 1.7 * math.pi) * left
	local fit = if screen.Y < 560 then 1.3 else 1 -- phones
	scale.Scale = fit * (1 + SWELL * left)
	reward.Rotation = TURN * wave

	local leaving = math.clamp((since - HOLD) / FADE, 0, 1)
	reward.GroupTransparency = leaving
	local gap, room = GAP * screen.Y, ROOM * fit * screen.Y
	local x = spot.X + gap
	if x + room > screen.X then x = spot.X - gap - room end -- no room on the right: the other side of the crosshair
	reward.Position = UDim2.fromOffset(x + FAR * wave * screen.Y, spot.Y + (FAR * wave2 * 0.6 - RISE * leaving) * screen.Y)
end

-- One more kill. streak: kills in a row, this one counted. at: the crosshair, in pixels of the glow (the whole screen).
function KillReward.add(streak: number, at: Vector2)
	local moreXP, moreStars = KillPay.of(Players.LocalPlayer, streak)
	local moreCash = if Bounty.on() then Bounty.pay(streak) else 0
	local now = os.clock()
	if step then
		cashBefore, cash = cash, cash + moreCash
		xpBefore, starsBefore = xp, stars
		xp += moreXP
		stars += moreStars
	else
		xp, stars, xpBefore, starsBefore = moreXP, moreStars, moreXP, moreStars
		cash, cashBefore = moreCash, moreCash
		reward.Cash.Visible, reward.Extra.Visible = false, false
		spot, startedAt = at, now
	end
	addedAt = now
	if moreCash > Bounties.Kill then
		reward.Extra.Text, reward.Extra.Visible = `{streak} in a row: {Bounty.text(moreCash - Bounties.Kill)} extra`, true
	end
	local color = COLORS[math.min(KillPay.level(streak), #COLORS)]
	local text = reward.XP.Label
	if color then Metal.dress(text, color) else text.UIGradient.Color = plain end
	if step == nil then step = RunService.RenderStepped:Connect(draw) end
	draw()
	reward.Visible = true
end

function KillReward.start(from: any)
	gui, reward = from, from.Reward
	plain = reward.XP.Label.UIGradient.Color
	scale = Instance.new("UIScale")
	scale.Parent = reward
end

return KillReward
