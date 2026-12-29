--!strict
-- Everything the game downloads ahead of time, in one line instead of all at once. A new player gets about 40 files a second, and
-- the guns, effects and outfits are about 1,700: asked for together, the saloon stayed grey for half a minute (2026-12-29).
-- Nothing starts until open(), when the saloon is there (Start). Never call PreloadAsync at the start of a controller; use later().

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")

local AT_ONCE = 8 -- things downloading at the same time: enough to use the whole line, few enough that what you look at now isn't kept waiting
local CORNER_TIME = 5 -- seconds something with a SurfaceAppearance is drawn in the corner

local Downloads = {
	MATCH = 1, -- who is in the next match, and its screens
	GAME = 2, -- every other outfit, gun and death
	MENUS = 3, -- behind a button
}

local opened = false
local running = 0
local lines: { { any } } = { {}, {}, {} }
local asked: { [any]: boolean } = {}
local waiting: { () -> () } = {}

local corner: ViewportFrame? = nil

-- Roblox can't preload a SurfaceAppearance: it only comes once it is drawn, and until then the gun is white (up to 2 seconds).
-- So one part is drawn for a moment in a few pixels nobody can see. Only the smallest: all parts of a gun or a case share one
-- surface, and drawing all of them made the game stutter for the first ten seconds.
local function drawInCorner(thing: Instance)
	local part: BasePart? = nil
	for _, surface in thing:GetDescendants() do
		local parent = surface.Parent
		if surface:IsA("SurfaceAppearance") and parent and parent:IsA("BasePart") and (part == nil or parent.Size.Magnitude < part.Size.Magnitude) then part = parent end
	end
	if part == nil then return end
	local view = corner
	if view == nil then
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "SurfaceLoader", false, -100
		view = Instance.new("ViewportFrame") :: ViewportFrame
		view.Size, view.BackgroundTransparency, view.ImageTransparency = UDim2.fromOffset(4, 4), 1, 0.99
		local camera = Instance.new("Camera")
		camera.CFrame = CFrame.new() -- looks along -Z
		camera.Parent = view
		view.CurrentCamera, view.Parent = camera, gui
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		corner = view
	end
	local copy = part:Clone() :: BasePart
	copy.CFrame, copy.Anchored = CFrame.new(0, 0, -2), true
	copy.Parent = view
	task.delay(CORNER_TIME, copy.Destroy, copy)
end

local function nextThing(): any
	for _, line in lines do
		if #line > 0 then return table.remove(line, 1) end
	end
	return nil
end

local function work()
	running += 1
	local thing = nextThing()
	while thing do
		pcall(ContentProvider.PreloadAsync, ContentProvider, { thing })
		if typeof(thing) == "Instance" then drawInCorner(thing) end
		thing = nextThing()
	end
	running -= 1
end

local function go()
	if not opened then return end
	for _ = running + 1, AT_ONCE do task.spawn(work) end
end

-- Puts things in the line, once each. Give many small things rather than one folder with everything in it.
function Downloads.later(order: number, things: { any })
	for _, thing in things do
		-- Something from a lower line that is needed sooner after all goes in twice: the second time costs nothing.
		if asked[thing] and order ~= Downloads.MATCH then continue end
		asked[thing] = true
		table.insert(lines[order], thing)
	end
	go()
end

-- Runs it once the saloon is there; right away if it already is.
function Downloads.whenOpen(callback: () -> ())
	if opened then task.spawn(callback) else table.insert(waiting, callback) end
end

function Downloads.open()
	if opened then return end
	opened = true
	print(string.format("[Downloads] In the saloon after %.1f seconds", time())) -- also in the log of a player's own Roblox
	for _, callback in waiting do task.spawn(callback) end
	table.clear(waiting)
	go()
end

return Downloads
