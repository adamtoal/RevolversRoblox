--!strict
-- Dollar amounts in the Bounty mode, green or red with a light top, like +Stars and +XP.
--   Cash.write(label, amount, look)  at once; Cash.count(label, amount, look)  the number runs there from what it was.
-- look: "Cash" (green) or "Loss" (red). The label needs a UIGradient.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bounty = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bounty") :: ModuleScript)

export type Look = "Cash" | "Loss"

local COUNT = 0.6 -- seconds a number takes to run
local STEP = 10 -- dollars

local function sequence(top: string, middle: string, bottom: string): ColorSequence
	local K, H = ColorSequenceKeypoint.new, Color3.fromHex
	return ColorSequence.new({ K(0, H(top)), K(0.22, H(top)), K(0.55, H(middle)), K(0.85, H(bottom)), K(1, H(bottom)) })
end

local Cash = {
	LOOKS = { Cash = sequence("e4ffc4", "86ea7c", "3fc257"), Loss = sequence("ffd0c0", "ff8a70", "f0452f") } :: { [Look]: ColorSequence },
}

local shown: { [any]: number } = {} -- the amount a label is at, or on its way to; gone with the label
local running: { [any]: { from: number, to: number, at: number } } = {}
local step: RBXScriptConnection?

function Cash.write(label: any, amount: number, look: Look)
	if shown[label] == nil then label.Destroying:Once(function() shown[label], running[label] = nil, nil end) end
	shown[label], running[label] = amount, nil
	label.Text, label.UIGradient.Color = Bounty.text(amount), Cash.LOOKS[look]
end

local function run()
	for label, item in running do
		local x = math.min((os.clock() - item.at) / COUNT, 1)
		label.Text = Bounty.text(if x == 1 then item.to else math.round((item.from + (item.to - item.from) * (1 - (1 - x) ^ 3)) / STEP) * STEP)
		if x == 1 then running[label] = nil end
	end
	if next(running) == nil and step then
		step:Disconnect()
		step = nil
	end
end

function Cash.count(label: any, amount: number, look: Look)
	local from = shown[label]
	if from == nil then return Cash.write(label, amount, look) end
	label.UIGradient.Color = Cash.LOOKS[look]
	if from == amount then return end
	shown[label], running[label] = amount, { from = from, to = amount, at = os.clock() }
	if step == nil then step = RunService.RenderStepped:Connect(run) end
end

return Cash
