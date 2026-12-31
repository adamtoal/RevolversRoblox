--!strict
-- progressBar(fill, part from 0 to 1): how full a bar is. Use this instead of setting the Size of a Fill.
-- A corner can't be rounder than half its frame, so a very short Fill gets sharper corners than its bar and sticks out of them.
-- This keeps it as round as the bar: never shorter than its two left and right corners together. Nothing at all at 0.

local TweenService = game:GetService("TweenService")

local function progressBar(fill: any, part: number, time: number?)
	fill.Visible = part > 0
	if part <= 0 then
		fill.Size = UDim2.fromScale(0, 1)
		return
	end
	local bar = fill.Parent
	local corner: UICorner = fill:FindFirstChildWhichIsA("UICorner")
	local size, round = bar.AbsoluteSize, bar:FindFirstChildWhichIsA("UICorner").CornerRadius.Scale
	if size.X == 0 or size.Y == 0 then -- just made: right after its size is known
		fill.Size = UDim2.fromScale(math.min(part, 1), 1)
		bar:GetPropertyChangedSignal("AbsoluteSize"):Once(function() progressBar(fill, fill.Size.X.Scale) end)
		return
	end
	local tall = size.Y / size.X -- of the bar's length
	local least = 2 * round * tall
	local long = math.clamp(part, least, 1)
	corner.CornerRadius = UDim.new(math.min(round * math.max(tall / long, 1), 0.5), 0) -- a radius is a part of the shortest side
	if time then
		if fill.Size.X.Scale < least then fill.Size = UDim2.fromScale(least, 1) end
		TweenService:Create(fill, TweenInfo.new(time), { Size = UDim2.fromScale(long, 1) }):Play()
	else
		fill.Size = UDim2.fromScale(long, 1)
	end
end

return progressBar
