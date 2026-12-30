--!strict
-- Places to go and routes to them, for every map without any setting up (docs/ASSETS.md, "Bots on a map").
-- Places: a map's spawns (not the lobby's, or bots crowd whoever joins; there they only go to the `Nav` parts), the parts in its optional `Nav` folder, and spots found at random that can be walked to.
-- They are found in the background the first time a map is played and kept by its name.
-- Routes come from PathfindingService, so PathfindingLinks and PathfindingModifiers in a map just work.
-- A link labelled "DoubleJump" is taken with a double jump (Bots/Walker).

local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Bots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Bots") :: ModuleScript)
local Participants = require(ReplicatedStorage.Shared:WaitForChild("Participants") :: ModuleScript)

local HEADROOM = 6 -- free height a place needs
local LANDS = 5 -- a route that ends farther than this from its goal didn't reach it

local Navigation = {}

type Area = { from: Vector3?, places: { Vector3 }, tries: number, searching: boolean }
local areas: { [string]: Area } = {}
local working = 0
local random = Random.new()

Navigation.routes, Navigation.failed = 0, 0 -- counted for the tests
Navigation.faces = {} :: { [Vector3]: Vector3 } -- a place from a `Nav` part -> which way its front looks
Navigation.current = {} :: { Vector3 } -- the places last asked for, for Debug

local rays = RaycastParams.new()
rays.RespectCanCollide = true
local raysAt = 0

-- Nothing solid between two spots; people don't count.
function Navigation.clear(from: Vector3, to: Vector3): boolean
	if os.clock() - raysAt > 0.5 then
		raysAt = os.clock()
		local bodies = {}
		for _, who in Participants.all() do
			local body = Participants.character(who)
			if body then table.insert(bodies, body) end
		end
		rays.FilterDescendantsInstances = bodies
	end
	return Workspace:Raycast(from, to - from, rays) == nil
end

-- Yields. The waypoints from one place to another, or nil if there is no way.
function Navigation.route(from: Vector3, to: Vector3): { PathWaypoint }?
	while working >= Bots.PathsAtOnce do task.wait() end
	working += 1
	local path = PathfindingService:CreatePath(Bots.Agent :: any)
	local ok = pcall(path.ComputeAsync, path, from, to)
	working -= 1
	Navigation.routes += 1
	if ok and path.Status == Enum.PathStatus.Success then
		local points = path:GetWaypoints()
		if #points > 1 and (points[#points].Position - to).Magnitude <= LANDS then return points end
	end
	Navigation.failed += 1
	return nil
end

-- Looks for more places until there are enough or the map is gone.
local function search(model: Model, area: Area)
	local bounds = model:FindFirstChild("Bounds") :: BasePart?
	local center, size
	if bounds then
		center, size = bounds.Position, bounds.Size
	else
		local cframe, extents = model:GetBoundingBox()
		center, size = cframe.Position, extents
	end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.RespectCanCollide = Enum.RaycastFilterType.Include, { model }, true
	local from = area.from :: Vector3
	local found = 0
	while area.tries < Bots.PlaceTries and found < Bots.Places and model.Parent do
		area.tries += 1
		local high = center + Vector3.new(random:NextNumber(-0.5, 0.5) * size.X, random:NextNumber(-0.5, 0.5) * size.Y, random:NextNumber(-0.5, 0.5) * size.Z)
		local floor = Workspace:Raycast(high, Vector3.yAxis * -size.Y, params)
		if floor == nil or floor.Normal.Y < 0.9 then continue end
		local spot = floor.Position
		if Workspace:Raycast(spot + Vector3.yAxis * 0.1, Vector3.yAxis * HEADROOM, params) then continue end
		local crowded = false
		for _, place in area.places do
			if (place - spot).Magnitude < Bots.PlaceSpacing then crowded = true end
		end
		if crowded or Navigation.route(from, spot) == nil then continue end
		table.insert(area.places, spot)
		found += 1
	end
	area.searching = false
end

-- Everywhere a bot can go on this map (or in the lobby). Grows for the first seconds.
function Navigation.places(model: Model, name: string): { Vector3 }
	local area = areas[name]
	if area == nil then
		area = { from = nil, places = {}, tries = 0, searching = false }
		for _, folder in { "Spawns", "Nav" } do
			local parts = model:FindFirstChild(folder)
			for _, part in parts and parts:GetChildren() or {} do
				if not part:IsA("BasePart") then continue end
				local top = part.Position + Vector3.yAxis * part.Size.Y / 2
				area.from = area.from or top
				if folder == "Nav" or model.Name ~= "Lobby" then table.insert(area.places, top) end
				if folder == "Nav" then
					Navigation.faces[top] = part.CFrame.LookVector
					if model.Name == "Lobby" then area.tries = Bots.PlaceTries end -- no others
				end
			end
		end
		areas[name] = area
	end
	if not area.searching and area.tries < Bots.PlaceTries and area.from then
		area.searching = true
		task.spawn(search, model, area)
	end
	Navigation.current = area.places
	return area.places
end

return Navigation
