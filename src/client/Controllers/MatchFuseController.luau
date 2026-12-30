--!strict
-- A match is about to start and you are in a menu: a fuse burns down along the bottom edge of the screen (hand-built
-- StarterGui.MatchFuse, numbers in Config/UiMotion.Fuse). It covers nothing of the menu and takes no clicks.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Fuse = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiMotion") :: ModuleScript) :: any).Fuse
local Juice = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Juice") :: ModuleScript) :: any
local MenuController = require(script.Parent:WaitForChild("MenuController") :: ModuleScript)

local TWIST = Vector2.new(0.36, 0.6) -- one twist of the rope, of the strip's height; they lean and overlap a little
local STEP = 0.36

local MatchFuseController = {}

function MatchFuseController.start()
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("MatchFuse") :: any
	local round = ReplicatedStorage:WaitForChild("Round")
	local strip, rope, spark = gui.Strip, gui.Strip.Rope, gui.Strip.Spark
	local up, ropeFor, sparkAt = 0, Vector2.zero, 0 -- up: 0 = below the screen, 1 = there

	local function layRope(size: Vector2)
		ropeFor = size
		rope:ClearAllChildren()
		for i = 0, math.ceil(size.X / (size.Y * STEP)) do
			local twist = gui.Templates.Twist:Clone()
			twist.Size = UDim2.fromOffset(size.Y * TWIST.X, size.Y * TWIST.Y)
			twist.Position = UDim2.new(0, i * size.Y * STEP, 0.56, 0)
			twist.Parent = rope
		end
	end

	RunService.PreRender:Connect(function(dt: number)
		local left = ((round:GetAttribute("EndsAt") or 0) :: number) - Workspace:GetServerTimeNow()
		local show = left > 0 and left <= Fuse.From and round:GetAttribute("State") == "Countdown" and player.Team ~= nil and MenuController.isOpen()
		if not show and up == 0 then return end
		up = if GuiService.ReducedMotionEnabled then (if show then 1 else 0) else math.clamp(up + (if show then dt else -dt) / Fuse.SlideTime, 0, 1)
		gui.Enabled = up > 0
		strip.AnchorPoint = Vector2.new(0, 1 - (1 - up) ^ 3)
		if strip.AbsoluteSize ~= ropeFor then layRope(strip.AbsoluteSize) end

		local burning = math.clamp(left / Fuse.From, 0, 1)
		rope.Size, gui.Strip.Burnt.Size = UDim2.fromScale(burning, 1), UDim2.fromScale(1 - burning, gui.Strip.Burnt.Size.Y.Scale)
		spark.Position = UDim2.fromScale(burning, spark.Position.Y.Scale)
		local now = os.clock()
		spark.Star.Rotation = now * 140 % 360
		spark.Glow.ImageTransparency = 0.25 + 0.12 * math.sin(now * 17) + 0.08 * math.sin(now * 29) -- flickers
		if show and now >= sparkAt then
			sparkAt = now + Fuse.SparkEvery
			Juice.fuseAt(spark)
		end
		local seconds = math.ceil(math.max(left, 0))
		gui.Strip.Label.Text = `Match starts in <font color="{if seconds <= Fuse.Hurry then "#ff7a4d" else "#ffcf55"}">{seconds}</font>`
	end)
end

return MatchFuseController
