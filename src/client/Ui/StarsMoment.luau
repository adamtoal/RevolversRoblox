--!strict
-- Every time the player gets Stars while a counter of them is on screen: they burst out and fly to it one by one, or the amount
-- slams in and dives into it (Config/UiMotion). A counter shows StarsMoment.stars(): what has arrived. What can be paid is the attribute.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any
local Juice = require(script.Parent:WaitForChild("Juice") :: ModuleScript) :: any
local robuxWindow = require(script.Parent:WaitForChild("RobuxWindow") :: ModuleScript) :: any
local inLobby = require(script.Parent:WaitForChild("InLobby") :: ModuleScript) :: any

local StarsMoment = {}

local player = Players.LocalPlayer
local random = Random.new()
local moved = Instance.new("BindableEvent")
StarsMoment.changed = moved.Event -- what stars() says went up

local held = 0 -- Stars that are still in the air
local source: GuiObject? = nil

local function screen(): any return (player :: any).PlayerGui end

local function commas(n: number): string
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

function StarsMoment.stars(): number
	return ((player:GetAttribute("Stars") or 0) :: number) - math.floor(held + 0.5)
end

-- Where the next Stars come out of: the button that was pressed for them.
function StarsMoment.from(object: GuiObject?) source = object end

-- The picture of the counter that is on screen, if any.
local function counter(): GuiObject?
	local gui = screen()
	if gui.Shop.Menu.Visible then return gui.Shop.Menu.Bar.Money.Coin end
	if gui.Loadout.Menu.Visible then return gui.Loadout.Menu.Canvas.Coins.Icon end
	if gui.Hud.Enabled and gui.Hud.Root.Visible then return gui.Hud.Root.Money.Coin end
	return nil
end

local function arrive(target: GuiObject, amount: number, spark: boolean)
	held = math.max(held - amount, 0)
	if held < 0.01 then held = 0 end
	moved:Fire()
	Juice.bump(target)
	if spark then Juice.sparksAt(target) end
end

local function fountain(amount: number, x: number, y: number, target: GuiObject)
	local n, k = math.clamp(6 + amount // 120, Config.CoinsFrom, Config.CoinsTo), Juice.unit()
	for i = 1, n do
		local coin = Instance.new("ImageLabel")
		coin.BackgroundTransparency, coin.Image = 1, screen().Shop.Menu.Bar.Money.Coin.Image
		local size = random:NextNumber(38, 54) * k
		-- Up out of the middle first, each its own way, and from there to the counter.
		local over = Vector2.new(x + random:NextNumber(-260, 260) * k, y - random:NextNumber(120, 330) * k)
		Juice.fly(coin, Vector2.new(x, y), over, target, (i - 1) * Config.CoinWait, Config.CoinTime * random:NextNumber(0.9, 1.1), Vector2.new(size, size), 0.75, random:NextNumber(-300, 300), function()
			arrive(target, amount / n, i % 4 == 0)
		end)
	end
	Juice.burstAt(x, y)
end

local function bigNumber(amount: number, target: GuiObject?)
	local big = screen().BuyMoment.Templates.Big:Clone()
	local label = big.Label
	big.Visible = true
	Juice.board(big) -- on the layer above every menu
	local slam, count, stay, dive = 0.16, Config.BigCount, Config.BigStay, 0.32
	local whole = slam + count + stay + dive
	label.Text = "+0"
	local burst = false
	local to = Vector2.zero
	Juice.play(big, whole, function(u)
		local t = u * whole
		label.UIScale.Scale = math.max(big.AbsoluteSize.Y * 0.8 / label.TextSize, 0.001) -- TextScaled would stop at 100 pixels
		label.Text = "+" .. commas(math.floor(amount * (1 - (1 - math.clamp((t - slam * 0.5) / count, 0, 1)) ^ 3) + 0.5))
		if t < slam then
			local s = 2.8 - 1.8 * (t / slam) ^ 2
			return 0, 0, s, s, -5 * (1 - t / slam)
		end
		if not burst then
			burst = true
			Juice.burstAt(big.AbsolutePosition.X + big.AbsoluteSize.X / 2, big.AbsolutePosition.Y + big.AbsoluteSize.Y / 2)
		end
		local since = t - slam
		local s = 1 + 0.12 * math.exp(-9 * since) * math.cos(since * 38)
		local v = math.clamp((t - (whole - dive)) / dive, 0, 1) ^ 2
		if v == 0 or target == nil then
			if v == 0 and target then to = target.AbsolutePosition + target.AbsoluteSize / 2 - big.AbsolutePosition - big.AbsoluteSize / 2 end
			return 0, -60 * v, s * (1 - v), s * (1 - v), 0
		end
		return to.X * v, to.Y * v, s * (1 - 0.9 * v), s * (1 - 0.9 * v), 0
	end, 0, function()
		big:Destroy()
		if target then arrive(target, amount, true) end
	end)
end

-- Stars the player has but shouldn't see in the counter yet (LobbyRewardsController); a negative amount gives them back.
function StarsMoment.hold(amount: number)
	held = math.max(held + amount, 0)
	moved:Fire()
end

-- And these of them fly to it now.
function StarsMoment.pour(amount: number, from: Vector2)
	local target = counter()
	if target == nil or GuiService.ReducedMotionEnabled then StarsMoment.hold(-amount) else fountain(amount, from.X, from.Y, target) end
end

function StarsMoment.start()
	local last = player:GetAttribute("Stars") :: number?
	player:GetAttributeChangedSignal("Stars"):Connect(function()
		local now = player:GetAttribute("Stars") :: number
		local before = last
		last = now
		if before == nil or now <= before or GuiService.ReducedMotionEnabled then return end
		local amount, from = now - before, source
		source = nil
		held += amount
		moved:Fire()
		robuxWindow()
		local target = counter()
		if target == nil then -- the daily punch card has no counter next to it
			held = math.max(held - amount, 0)
			moved:Fire()
			if inLobby() and screen().LevelRewards.Menu.Visible then bigNumber(amount, nil) end
			return
		end
		if amount >= Config.BigFrom and Juice.pick("Stars", { "Fountain", "Big" }) == "Big" then
			bigNumber(amount, target)
			return
		end
		local middle = if from and from:IsDescendantOf(screen()) then from.AbsolutePosition + from.AbsoluteSize / 2 else Juice.middle()
		fountain(amount, middle.X, middle.Y, target)
	end)
end

return StarsMoment
