--!strict
-- Gives a map its own light (Config/Looks) while the camera is on it, and the place's own light back everywhere else.
-- It goes by the camera, so menus with their own stage keep their light even when opened during a match.
-- Also leaves out what the Graphics setting says (Config/Graphics).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Looks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Looks") :: ModuleScript)
local Ui = (script.Parent :: any).Parent:WaitForChild("Ui")
local Graphics = require(Ui:WaitForChild("Graphics") :: ModuleScript) :: any
local PlayerSettings = require(Ui:WaitForChild("PlayerSettings") :: ModuleScript) :: any

local SCENERY = "Scenery" -- tag of particle emitters that are only there for the looks
local MARGIN = 100 -- studs around the map's Bounds that still count as on it

local LightingController = {}

function LightingController.start()
	local round = ReplicatedStorage:WaitForChild("Round")
	local clouds = Instance.new("Clouds")
	local before: { [Instance]: { [string]: any } } = {} -- the place's own values of all that is changed now
	local areas: { [string]: { frame: CFrame, half: Vector3 } } = {} -- kept, as Bounds can stream out
	local current: string?
	local shadows = Lighting.GlobalShadows -- the place's own

	local function addScenery(item: Instance) (item :: ParticleEmitter).Enabled = Graphics.level().Scenery end

	local function fitShadows()
		if current == nil then Lighting.GlobalShadows = shadows and Graphics.level().Shadows end -- the maps have none
	end

	local function put(name: string?)
		for item, values in before do
			for property, value in values do (item :: any)[property] = value end
		end
		table.clear(before)
		current, clouds.Parent = name, nil
		if not name then
			fitShadows()
			return
		end
		for target, values in Looks[name] do
			local item: Instance? = if target == "Lighting" then Lighting elseif target == "Clouds" then clouds else Lighting:FindFirstChild(target)
			if not item then continue end
			local old = {}
			for property, value in values do
				old[property] = (item :: any)[property];
				(item :: any)[property] = value
			end
			before[item] = old
		end
		if Looks[name].Clouds then clouds.Parent = Workspace.Terrain end
	end

	PlayerSettings.follow(Graphics.Setting, function()
		local level = Graphics.level();
		(Lighting:WaitForChild("SunRays") :: SunRaysEffect).Enabled = level.SunRays
		clouds.Enabled = level.Clouds
		fitShadows()
		for _, item in CollectionService:GetTagged(SCENERY) do addScenery(item) end
	end)
	CollectionService:GetInstanceAddedSignal(SCENERY):Connect(addScenery)

	RunService.RenderStepped:Connect(function()
		local name = round:GetAttribute("Map")
		local map = Workspace:FindFirstChild("Map")
		local wanted: string?
		if map and name and Looks[name] then
			local bounds = map:FindFirstChild("Bounds")
			if bounds and bounds:IsA("BasePart") then areas[name] = { frame = bounds.CFrame, half = bounds.Size / 2 + Vector3.one * MARGIN } end
			local area = areas[name]
			if area then
				local at = area.frame:PointToObjectSpace((Workspace.CurrentCamera :: Camera).CFrame.Position)
				if math.abs(at.X) < area.half.X and math.abs(at.Y) < area.half.Y and math.abs(at.Z) < area.half.Z then wanted = name end
			end
		end
		if wanted ~= current then put(wanted) end
	end)
end

return LightingController
