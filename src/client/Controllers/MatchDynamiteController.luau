--!strict
-- The countdown to the next match for who stands in the saloon: dynamite at the top of the screen (hand-built StarterGui.MatchDynamite,
-- numbers in Config/UiMotion.Dynamite). The end of its fuse glows; for the last seconds it burns down, as long as the one at the bottom of
-- a menu, which takes over while a menu is open (MatchFuseController; the sound of both is there). Then it blows up.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UiMotion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any
local Juice = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Juice") :: ModuleScript) :: any
local UiSounds = require(script.Parent.Parent.Ui:WaitForChild("UiSounds") :: ModuleScript) :: any
local MapVoteController = require(script.Parent:WaitForChild("MapVoteController") :: ModuleScript) :: any
local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript)

local Fuse, Dynamite = UiMotion.Fuse, UiMotion.Dynamite
local PHONE_HEIGHT = 560
local H = Color3.fromHex
local function colors(a: string, b: string, c: string): ColorSequence
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, H(a)), ColorSequenceKeypoint.new(0.5, H(b)), ColorSequenceKeypoint.new(1, H(c)) })
end
local GOLD, HOT = colors("fff3b0", "ffd64f", "ffa51f"), colors("ffd9b8", "ff8a4d", "f2381f")

local MatchDynamiteController = {}

-- 0 to 1, a little too far on the way
local function settle(u: number): number
	return TweenService:GetValue(math.clamp(u, 0, 1), Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

local FIRE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, H("fff6c8")), ColorSequenceKeypoint.new(0.2, H("ffd04a")), ColorSequenceKeypoint.new(0.45, H("ff8a2e")),
	ColorSequenceKeypoint.new(0.75, H("d9704a")), ColorSequenceKeypoint.new(1, H("a87a62")),
})
local function heat(u: number): Color3
	local keys = FIRE.Keypoints
	for i = 2, #keys do
		if u <= keys[i].Time then return keys[i - 1].Value:Lerp(keys[i].Value, (u - keys[i - 1].Time) / (keys[i].Time - keys[i - 1].Time)) end
	end
	return keys[#keys].Value
end

-- How the explosion looks t seconds in: it swells white hot, bursts into puffs of fire, and the sticks and the label fly off.
function MatchDynamiteController.blow(stage: any, t: number)
	local bundle, blast, flash = stage.Bundle, stage.Blast, stage.Flash
	local swell = t / Dynamite.Swell
	bundle.Visible, blast.Visible = swell < 1, swell >= 1
	stage.Spark.Visible, stage.Cord.Visible, stage.CordBack.Visible = false, false, false
	bundle.UIScale.Scale, bundle.Hot.BackgroundTransparency = 1 + 0.18 * swell, 1 - 0.85 * swell
	flash.Visible, flash.ImageTransparency = t < Dynamite.Flash, 0.1 + 0.9 * math.min(t / Dynamite.Flash, 1)
	if swell < 1 then return end

	local u = math.min((t - Dynamite.Swell) / Dynamite.Blast, 1)
	local function out(x: number): number return 1 - (1 - math.min(x, 1)) ^ 4 end
	for _, puff in blast.Puffs:GetChildren() do
		local late = puff:GetAttribute("Late") or 0
		local to, full = puff:GetAttribute("To") :: Vector2, puff:GetAttribute("Full") :: UDim2
		local far = 0.3 + 0.7 * out(u * 1.8)
		local size = (0.45 + 0.65 * out(u * 4)) * (1 - math.clamp((u - 0.35) / 0.65, 0, 1) ^ 1.6)
		puff.Position = UDim2.fromScale(0.5 + to.X * far, 0.5 + to.Y * far - 0.25 * u * u)
		puff.Size = UDim2.fromScale(full.X.Scale * size, full.Y.Scale * size)
		if puff.ZIndex == 2 then puff.BackgroundColor3 = heat(math.clamp(u * 1.15 - late, 0, 1)) end
	end
	for _, bit in blast.Bits:GetChildren() do
		local from, to = bit:GetAttribute("From") :: Vector2, bit:GetAttribute("To") :: Vector2
		local far = out(u * 1.1)
		local size: UDim2 = bit:GetAttribute("Full") or bit.Size
		if bit:GetAttribute("Full") == nil then bit:SetAttribute("Full", size) end
		local left = 1 - math.clamp((u - 0.6) / 0.4, 0, 1) ^ 2
		bit.Position = UDim2.fromScale(from.X + to.X * far, from.Y + to.Y * far + 1.1 * u * u)
		bit.Rotation, bit.Size = (bit:GetAttribute("Spin") :: number) * far, UDim2.fromScale(size.X.Scale * left, size.Y.Scale * left)
	end
	local ring = 0.8 + 2.6 * out(u * 1.2)
	blast.Ring.Size = UDim2.fromScale(118 / 258 * ring, ring)
	blast.Ring.UIStroke.Transparency, blast.Ring.UIStroke.Thickness = math.clamp(u * 1.8, 0, 1), 0.06 * (1 - u)
end

function MatchDynamiteController.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local gui, hud = playerGui:WaitForChild("MatchDynamite") :: any, playerGui:WaitForChild("Hud") :: any
	local sign = (playerGui:WaitForChild("MapVote") :: any):WaitForChild("Root"):WaitForChild("Sign")
	local round = ReplicatedStorage:WaitForChild("Round")
	local stage = gui:WaitForChild("Stage")
	local bundle, spark = stage:WaitForChild("Bundle"), stage:WaitForChild("Spark")
	local number = bundle:WaitForChild("Number")
	local place = stage.Position

	local cord: { { front: any, back: any } } = {} -- 1 is at the dynamite
	for i = 1, #stage.Cord:GetChildren() do
		cord[i] = { front = stage.Cord[tostring(i)], back = stage.CordBack[tostring(i)] }
	end
	local function burn(part: number) -- part: what is left of the fuse
		local left = part * #cord
		for i, bead in cord do
			local there = i <= left
			if bead.front.Visible ~= there then bead.front.Visible, bead.back.Visible = there, there end
		end
		local at = math.clamp(left + 0.5, 1, #cord)
		local i = math.min(math.floor(at), #cord - 1)
		spark.Position = cord[i].front.Position:Lerp(cord[i + 1].front.Position, at - i)
	end

	local up, sparkAt = 0, 0 -- up: 0 = above the screen, 1 = there
	local endedAt: number? = nil -- when it went off
	local left = 0 -- seconds on it
	local voting, votingAt = false, 0 -- the vote sign is up, and since when that or the opposite is so
	local size, sizeFrom = 1, 1 -- smaller above the vote sign
	RunService.PreRender:Connect(function(dt: number)
		local phone, still = gui.AbsoluteSize.Y < PHONE_HEIGHT, GuiService.ReducedMotionEnabled
		local toGo = ((round:GetAttribute("EndsAt") or 0) :: number) - Workspace:GetServerTimeNow()
		local free = hud.Enabled and hud.Root.Visible and not MenuController.isOpen()
		local counting = round:GetAttribute("State") == "Countdown" and toGo > 0 and player.Team ~= nil and not player:GetAttribute("SittingOut")
		local signUp = sign.Visible and not MapVoteController.away() -- away as soon as it starts to leave
		local show = counting and free and not (signUp and phone) -- on phones there is no room above the vote sign
		if show then
			endedAt, left = nil, toGo
		elseif up == 1 and left > 0 and left < 0.5 and free and toGo <= 0 then
			endedAt, left = os.clock(), 0
			UiSounds.play("Boom")
			Juice.burstAt(stage.AbsolutePosition.X + stage.AbsoluteSize.X / 2, stage.AbsolutePosition.Y + stage.AbsoluteSize.Y / 2, 9)
		end
		local over = if endedAt then os.clock() - endedAt else 0
		local there = show or endedAt ~= nil and over < Dynamite.Over
		up = if still then (if there then 1 else 0) else math.clamp(up + (if there then dt / Dynamite.Drop else -dt / Dynamite.Leave), 0, 1)
		if gui.Enabled ~= (up > 0) then gui.Enabled = up > 0 end
		if signUp ~= voting then voting, votingAt, sizeFrom = signUp, os.clock(), size end
		local full = if voting then Dynamite.Voting else 1
		if up == 0 or still then sizeFrom = full end
		local t = os.clock() - votingAt
		size = full + (sizeFrom - full) * math.exp(-Dynamite.BounceCalm * t) * (if voting then 1 else math.cos(Dynamite.BounceSpeed * t)) -- back to full size with a bounce
		if up == 0 then return end

		local seconds = math.ceil(left)
		local lit = left > 0 and left <= Fuse.From
		local since = if still then 1 else seconds - left -- since the number changed
		local pop = if lit then math.exp(-7 * since) else 0
		local grown = if left > Fuse.From then 0 elseif still then 1 else settle((Fuse.From - left) / Dynamite.Grow)
		local shake = if lit and left <= Fuse.Hurry and not still then math.sin(os.clock() * 55) * Dynamite.Shake else 0
		stage.UIScale.Scale = (Dynamite.Small + (1 - Dynamite.Small) * grown) * (if phone then Dynamite.Phone else 1) * size
		stage.Position = UDim2.new(0.5, shake, (if phone then Dynamite.PhoneY else place.Y.Scale) - (1 - (if there then settle(up) else up)) * Dynamite.Above, 0)
		number.UIScale.Scale = 1 + Dynamite.Pop * pop
		number.UIGradient.Color = if left > 0 and seconds <= Fuse.Hurry then HOT else GOLD
		if left > 0 then number.Text = tostring(seconds) end
		stage.Label.Text = if left > 0 then "Next match" else "Match starting!"

		burn(math.min(left / Fuse.From, 1))
		if left == 0 and not still then
			MatchDynamiteController.blow(stage, over)
		else
			bundle.Visible, bundle.Hot.BackgroundTransparency, stage.Blast.Visible, stage.Flash.Visible = left > 0, 1, false, false
			bundle.UIScale.Scale = 1 + Dynamite.PopAll * pop
			spark.Visible, stage.Cord.Visible, stage.CordBack.Visible = left > 0, true, true
			local now = os.clock()
			spark.Star.Rotation = now * 140 % 360
			spark.Glow.ImageTransparency = 0.25 + 0.12 * math.sin(now * 17) + 0.08 * math.sin(now * 29)
			if now >= sparkAt then
				sparkAt = now + Fuse.SparkEvery
				Juice.fuseAt(spark)
			end
		end
	end)
end

return MatchDynamiteController
