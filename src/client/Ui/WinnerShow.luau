--!strict
-- What happens around the winners of a show (Config/WinnerShows): shots, glass, the hat, stars. Ui/WinnerRig moves them.
--   local show = WinnerShow.new(name, people, at, gui)   show.pose(t)   show.draw(t, camera)   show.shake(t)   show.stop()
-- people: { character, motor, home, facing } each, best first. Every gun fires its own shots (ShotEffects).
-- Looks: StarterGui.WinnerScreen.Root.Show and Assets.Effects.WinnerShow. Places on screen are pixels of a 1600 x 732 picture.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("WinnerShows") :: ModuleScript) :: any
local Effects = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Effects")
local ShotEffects = require(Effects:WaitForChild("ShotEffects") :: ModuleScript) :: any
local WinnerRig = require(script.Parent:WaitForChild("WinnerRig") :: ModuleScript)

local WIDTH, HEIGHT = 1600, 732
local GLASS = 1.6 -- studs from the camera to the glass
local REACH = 0.055 -- seconds from a shot to its hole
local CRACK, RIM = Color3.fromRGB(250, 253, 255), Color3.fromRGB(23, 16, 12)
local PANE = Color3.fromRGB(226, 243, 255)
local ACROSS, DOWN = 8, 4 -- the pane, in squares of two pieces
local FALL, GONE = 760, 1.6 -- pixels per second², seconds
local SKY = 4.5 -- studs over the muzzle where the stars burst

type Piece = { parts: { BasePart }, offsets: { CFrame }, x: number, y: number, vx: number, vy: number, axis: Vector3, spin: number, from: number }

local WinnerShow = {}

local random = Random.new()

-- The first show in turn that these winners can do.
function WinnerShow.pick(turn: number, winners: number): string
	for i = 0, #Config.Order - 1 do
		local name = Config.Order[(turn - 1 + i) % #Config.Order + 1]
		if name ~= "Hat" or winners >= #Config.Hat.Fire then return name end
	end
	return Config.Order[1]
end

local function tween(object: Instance, time: number, goal: { [string]: any })
	TweenService:Create(object, TweenInfo.new(time, Enum.EasingStyle.Quad), goal):Play()
end

local function glassPart(class: string, size: Vector3, transparency: number): BasePart
	local part = Instance.new(class) :: any
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material, part.Color, part.Transparency, part.Size = Enum.Material.SmoothPlastic, PANE, transparency, size
	return part
end

-- A flat triangle of two wedges, and two bright edges.
local function triangle(a: Vector3, b: Vector3, c: Vector3, see: number, thick: number): ({ BasePart }, { CFrame })
	if (b - a).Magnitude > (c - b).Magnitude and (b - a).Magnitude > (c - a).Magnitude then
		a, c = c, a
	elseif (c - a).Magnitude > (c - b).Magnitude then
		a, b = b, a
	end
	local ab, ac, bc = b - a, c - a, c - b -- bc is the longest
	local right = ac:Cross(ab).Unit
	local up, back = bc:Cross(right).Unit, bc.Unit
	local tall = math.abs(ab:Dot(up))
	local parts = {
		glassPart("WedgePart", Vector3.new(thick, tall, math.abs(ab:Dot(back))), see),
		glassPart("WedgePart", Vector3.new(thick, tall, math.abs(ac:Dot(back))), see),
		glassPart("Part", Vector3.new(thick * 1.5, thick * 1.5, ab.Magnitude), 0.2),
		glassPart("Part", Vector3.new(thick * 1.5, thick * 1.5, bc.Magnitude), 0.2),
	}
	return parts, { CFrame.fromMatrix((a + b) / 2, right, up, back), CFrame.fromMatrix((a + c) / 2, -right, up, -back), CFrame.lookAt((a + b) / 2, b), CFrame.lookAt((b + c) / 2, c) }
end

local function line(parent: Instance, points: { Vector2 }, color: Color3, thick: number, z: number, shift: number, closed: boolean?)
	local path = Instance.new("Path2D")
	local list = {}
	for _, p in points do table.insert(list, Path2DControlPoint.new(UDim2.new(p.X, shift, p.Y, shift))) end
	path.Color3, path.Thickness, path.ZIndex, path.Closed = color, thick, z, closed == true
	path.Parent = parent
	path:SetControlPoints(list)
end

-- A bullet hole with cracks around it, 400 pixels wide; it grows out of the middle.
local function hole(parent: GuiObject, at: Vector2, scale: number)
	local frame = Instance.new("Frame")
	frame.AnchorPoint, frame.BackgroundTransparency = Vector2.one / 2, 1
	frame.Position, frame.Size = UDim2.fromScale(at.X / WIDTH, at.Y / HEIGHT), UDim2.fromScale(0.05, 0.05 * WIDTH / HEIGHT)
	frame.Parent = parent
	local function spot(angle: number, far: number): Vector2 return Vector2.new(0.5 + math.cos(angle) * far / 400, 0.5 + math.sin(angle) * far / 400) end
	local count = random:NextInteger(9, 12)
	local ways = {}
	for i = 1, count do
		local angle = (i + random:NextNumber(0, 0.7)) / count * 2 * math.pi
		ways[i] = angle
		local far, long = 9, 55 + random:NextNumber() * random:NextNumber() * 190
		local points = { spot(angle, far) }
		while far < long do
			far += random:NextNumber(16, 42)
			angle += random:NextNumber(-0.17, 0.17)
			table.insert(points, spot(angle, far))
		end
		line(frame, points, RIM, 2.4 * scale, 1, 1.5 * scale)
		line(frame, points, CRACK, 1.9 * scale, 2, 0)
	end
	for _, ring in { 27, 50 } do
		for i = 1, count do
			if random:NextNumber() > 0.62 then continue end
			local a, b = ways[i], if i == count then ways[1] + 2 * math.pi else ways[i + 1]
			line(frame, { spot(a, ring * random:NextNumber(0.85, 1.15)), spot(b, ring * random:NextNumber(0.85, 1.15)) }, CRACK, 1.4 * scale, 2, 0)
		end
	end
	for z, look in { { CRACK, 1.3 }, { RIM, 0.85 } } do
		local points = {}
		for i = 1, 12 do table.insert(points, spot(i / 12 * 2 * math.pi, random:NextNumber(4.2, 6.4) * (look[2] :: number))) end
		line(frame, points, look[1] :: Color3, 11 * (look[2] :: number) * scale, 2 + z, 0, true)
	end
	tween(frame, 0.07, { Size = UDim2.fromScale(400 / WIDTH, 400 / HEIGHT) })
end

function WinnerShow.new(name: string, people: { any }, at: CFrame, gui: any): any
	local show = Config[name]
	local looks = Effects:WaitForChild("WinnerShow") :: any
	local layer = gui.Root.Show
	local stage, flash = layer.Stage, layer.Flash
	local rigs: { any } = {}
	local made: { Instance } = {}
	local pieces: { Piece } = {}
	local events: { { at: number, run: () -> () } } = {}
	local shakeFrom, shakeHard = -math.huge, 0
	local clock = 0
	local camera = Workspace.CurrentCamera :: Camera

	local glass = Instance.new("Folder")
	glass.Name = "WinnerGlass"
	glass.Parent = Workspace
	table.insert(made, glass)

	local function add<T>(item: T): T
		table.insert(made, item :: any)
		return item
	end
	local function on(time: number, run: () -> ()) table.insert(events, { at = time, run = run }) end
	local function shake(hard: number) shakeFrom, shakeHard = clock, hard end
	local function muzzle(who: number): Attachment return people[who].character.Revolver.Frame.Muzzle end
	local function blink(strong: number, time: number)
		flash.BackgroundTransparency = 1 - strong
		tween(flash, time, { BackgroundTransparency = 1 })
	end
	-- The picture's pixels on this screen, and studs per pixel one stud from the camera.
	local function pixel(): number
		local view = camera.ViewportSize
		return math.min(view.X / WIDTH, view.Y / HEIGHT) * 2 * math.tan(math.rad(camera.FieldOfView / 2)) / view.Y
	end
	local function onGlass(x: number, y: number, far: number): Vector3
		local size = pixel() * far
		return Vector3.new((x - WIDTH / 2) * size, (HEIGHT / 2 - y) * size, -far)
	end
	local function burst(look: string, place: Vector3): any
		local effect = add(looks[look]:Clone())
		effect.Parent = Workspace.Terrain
		effect.WorldCFrame = at.Rotation + place
		for _, emitter in effect:GetChildren() do emitter:Emit(emitter:GetAttribute("Count")) end
		return effect
	end

	local function chips(x: number, y: number)
		for _ = 1, 9 do
			local size = random:NextNumber(4, 10) * pixel() * GLASS
			local part = glassPart("WedgePart", Vector3.new(size / 5, size, size), 0.1)
			part.Parent = glass
			local angle, fast = random:NextNumber(0, 2 * math.pi), random:NextNumber(90, 350)
			table.insert(pieces, { parts = { part }, offsets = { CFrame.Angles(0, math.pi / 2, 0) }, x = x, y = y, vx = math.cos(angle) * fast, vy = math.sin(angle) * fast - 60, axis = random:NextUnitVector(), spin = random:NextNumber(5, 14), from = clock })
		end
	end

	local function smash()
		stage.Holes:ClearAllChildren()
		local view = camera.ViewportSize
		local size = math.min(view.X / WIDTH, view.Y / HEIGHT)
		local wide, tall = view.X / size, view.Y / size -- the whole screen, also what is beside the picture
		local corners: { Vector2 } = {}
		for j = 0, DOWN do
			for i = 0, ACROSS do
				local x = i + (if i % ACROSS == 0 then 0 else random:NextNumber(-0.38, 0.38))
				local y = j + (if j % DOWN == 0 then 0 else random:NextNumber(-0.38, 0.38))
				table.insert(corners, Vector2.new(WIDTH / 2 + (x / ACROSS - 0.5) * wide, HEIGHT / 2 + (y / DOWN - 0.5) * tall))
			end
		end
		local middle = Vector2.new(600, 340)
		for j = 0, DOWN - 1 do
			for i = 1, ACROSS do
				local first = j * (ACROSS + 1) + i
				local a, b, c, d = corners[first], corners[first + 1], corners[first + ACROSS + 2], corners[first + ACROSS + 1]
				for _, t in if random:NextNumber() < 0.5 then { { a, b, c }, { a, c, d } } else { { a, b, d }, { b, c, d } } do
					local mid = (t[1] + t[2] + t[3]) / 3
					local home = onGlass(mid.X, mid.Y, GLASS)
					local parts, offsets = triangle(onGlass(t[1].X, t[1].Y, GLASS) - home, onGlass(t[2].X, t[2].Y, GLASS) - home, onGlass(t[3].X, t[3].Y, GLASS) - home, random:NextNumber(0.62, 0.88), 1.3 * pixel() * GLASS)
					for _, part in parts do part.Parent = glass end
					local way = mid - middle
					table.insert(pieces, {
						parts = parts, offsets = offsets, x = mid.X, y = mid.Y, vx = way.X * random:NextNumber(0.35, 0.75), vy = way.Y * 0.3 - random:NextNumber(60, 250),
						axis = random:NextUnitVector(), spin = random:NextNumber(3, 7), from = clock + way.Magnitude / 2600 + random:NextNumber(0, 0.05),
					})
				end
			end
		end
		shake(16)
		blink(0.55, 0.22)
	end

	local function fall(t: number)
		local parts: { BasePart }, places: { CFrame } = {}, {}
		for i = #pieces, 1, -1 do
			local piece = pieces[i]
			local u = math.max(t - piece.from, 0)
			if u > GONE then
				for _, part in piece.parts do part:Destroy() end
				table.remove(pieces, i)
				continue
			end
			local frame = camera.CFrame * CFrame.new(onGlass(piece.x + piece.vx * u, piece.y + piece.vy * u + FALL * u * u, GLASS)) * CFrame.fromAxisAngle(piece.axis, piece.spin * u)
			for k, part in piece.parts do
				table.insert(parts, part)
				table.insert(places, frame * piece.offsets[k])
			end
		end
		if #parts > 0 then Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged) end
	end

	for i, person in people do rigs[i] = WinnerRig.new(person.character, person.motor, show, i, at, person.home, person.facing) end

	if name == "Glass" then
		local holes = 0
		for _, fire in show.Fire do
			local who = fire[2]
			if who > #people then continue end
			holes += 1
			local spot = if fire[1] < show.Smash - REACH then show.Holes[holes] else nil -- the last shots break it all
			on(fire[1], function() ShotEffects.play(muzzle(who), camera.CFrame * (if spot then onGlass(spot.X, spot.Y, GLASS) else Vector3.new(0, -0.5, -GLASS))) end)
			if spot then
				on(fire[1] + REACH, function()
					hole(stage.Holes, spot, stage.AbsoluteSize.Y / HEIGHT)
					chips(spot.X, spot.Y)
					shake(7)
				end)
			end
		end
		on(show.Smash, smash)
		local smoke: any
		on(show.Smoke[1], function()
			smoke = add(looks.Smoke.Wisp:Clone())
			smoke.Parent = muzzle(1)
		end)
		on(show.Smoke[2], function() smoke.Enabled = false end)
		on(show.Blow, function() burst("Blown", muzzle(1).WorldPosition) end)
	elseif name == "Hat" then
		for _, fire in show.Fire do
			on(fire[1], function()
				local hat = rigs[1].hatAt(fire[1])
				ShotEffects.play(muzzle(fire[2]), hat)
				burst("HatHit", hat)
				shake(4)
				local seen = camera:WorldToViewportPoint(hat)
				local view = camera.ViewportSize
				local ring = add(gui.Templates.Ring:Clone())
				ring.Visible = true
				ring.Position = UDim2.fromScale(seen.X / view.X, seen.Y / view.Y)
				ring.Parent = layer
				tween(ring, 0.5, { Size = UDim2.fromScale(ring.Size.X.Scale * 4.3, ring.Size.Y.Scale * 4.3) })
				tween(ring.UIStroke, 0.5, { Transparency = 1, Thickness = 0.01 })
			end)
		end
		on(show.Land, function() burst("HatOn", rigs[1].hatAt(show.Land)) end)
	elseif name == "Tricks" then
		for _, fire in show.Fire do
			local who = fire[2]
			if who > #people then continue end
			local sky: Vector3
			on(fire[1], function()
				sky = muzzle(who).WorldPosition + at:VectorToWorldSpace(Vector3.new(random:NextNumber(-1.2, 1.2), SKY * random:NextNumber(0.7, 1), 0))
				ShotEffects.play(muzzle(who), sky)
			end)
			on(fire[1] + 0.1, function() burst("Stars", sky) end)
		end
		on(show.Rain, function()
			local rain = add(looks.Rain:Clone())
			rain.CFrame = at * CFrame.new(rain:GetAttribute("Place"))
			rain.Parent = Workspace
		end)
	end
	table.sort(events, function(a, b) return a.at < b.at end)

	local self = {}
	function self.pose(t: number)
		for _, rig in rigs do rig.pose(t) end
	end
	function self.draw(t: number, eye: Camera)
		clock, camera = t, eye
		while events[1] and t >= events[1].at do table.remove(events, 1).run() end
		fall(t)
	end
	function self.shake(t: number): CFrame
		local left = 1 - (t - shakeFrom) / 0.3
		if left <= 0 or left > 1 then return CFrame.identity end
		local hard = shakeHard * left / WIDTH * 1.5
		return CFrame.Angles(hard * math.cos(t * 130), hard * math.sin(t * 110), 0)
	end
	function self.stop()
		for _, item in made do item:Destroy() end
		table.clear(events)
		stage.Holes:ClearAllChildren()
		flash.BackgroundTransparency = 1
	end
	return self
end

return WinnerShow
