--!strict
-- First-person viewmodel: a local copy of the right arm and revolver, drawn in front of the camera.
-- The real character's pose can't be changed from a script under Server Authority (Roblox re-applies
-- the animated pose before drawing), so in first person the real body is hidden and this copy is shown.
-- Each part's pose is read relative to the body (head position, facing direction), not the camera, so
-- looking around doesn't move the arm on screen; it is then drawn relative to the camera. Each part
-- follows its standing pose, blended toward the live animated pose by Config.Camera.FirstPersonSway. Local and visual only: nobody else sees it, and hits never use it.
-- Used by CameraController (no start function).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Camera = require(Config:WaitForChild("Camera") :: ModuleScript)
local Combat = require(Config:WaitForChild("Combat") :: ModuleScript)
local Charms = require(Config:WaitForChild("Charms") :: ModuleScript)
local charmSwing = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("CharmSwing") :: ModuleScript)
local Revolver = require(Config.Parent:WaitForChild("Revolver") :: ModuleScript) :: any

-- How fast the sway blends between "follow the arm fully" (while Fire plays) and FirstPersonSway.
local RECOIL_BLEND_SPEED = 12
local TURN = Camera.FirstPersonGunTurn
local PLACE = CFrame.new(Camera.FirstPersonGun) * CFrame.fromEulerAnglesYXZ(math.rad(TURN.X), math.rad(TURN.Y), math.rad(TURN.Z))
-- Seconds after a roll ends before the viewmodel follows the arm again (the roll animation fading out).
local ROLL_SETTLE = 0.3

local ARM_PARTS = { "RightUpperArm", "RightLowerArm", "RightHand" }
-- Keep only what draws the part's surface; joints and attachments would tie the copy to the character.
local KEEP_CHILDREN = { SurfaceAppearance = true, Decal = true, Texture = true, SpecialMesh = true, SurfaceGui = true }

type Tracked = { source: BasePart, view: BasePart }

local Viewmodel = {}

local model: Model? = nil
local builtFor: Model? = nil
local tracked: { Tracked } = {} -- arm parts and the revolver Frame: follow their camera-relative pose
local gunParts: { Tracked } = {} -- other revolver parts: follow the Frame, keeping their own animation
local charm: Tracked? = nil -- what hangs from the gun swings by itself (Shared/Charm)
local plate: Tracked? = nil -- the sheet with the kills on a badge
local swing: charmSwing.Swing? = nil
local viewFrame: BasePart? = nil
local sourceFrame: BasePart? = nil
local rest: { [BasePart]: CFrame } = {}
local recoilUntil = 0 -- os.clock() until which the viewmodel follows the arm fully (Fire animation)
local follow = Camera.FirstPersonSway -- current share of the live animation shown

local function prepare(part: BasePart)
	for _, child in part:GetChildren() do
		if not KEEP_CHILDREN[child.ClassName] then
			child:Destroy()
		end
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.LocalTransparencyModifier = 0
end

-- An offset within the charm, at the size it has in your hand.
local function smaller(offset: CFrame): CFrame
	return offset - offset.Position * (1 - Charms.FirstPersonScale)
end

local function clear()
	if model then
		model:Destroy()
	end
	model, builtFor, viewFrame, sourceFrame = nil, nil, nil, nil
	tracked, gunParts, rest = {}, {}, {}
	charm, plate, swing = nil, nil, nil
end

local function build(character: Model): boolean
	clear()
	local revolver = character:FindFirstChild("Revolver")
	local frame = revolver and revolver:FindFirstChild("Frame") :: BasePart?
	if revolver == nil or frame == nil then return false end

	local newModel = Instance.new("Model")
	newModel.Name = "Viewmodel"
	-- A Humanoid plus copies of the clothing makes the arm copy wear the same shirt as the character.
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = newModel
	for _, child in character:GetChildren() do
		if child:IsA("Shirt") or child:IsA("BodyColors") then
			child:Clone().Parent = newModel
		end
	end

	for _, name in ARM_PARTS do
		local source = character:FindFirstChild(name) :: BasePart?
		if source == nil then return false end
		local view = source:Clone()
		prepare(view)
		view.Size *= Camera.FirstPersonArmScale
		view.Parent = newModel
		table.insert(tracked, { source = source, view = view })
	end

	for _, source in revolver:GetDescendants() do
		if source:IsA("BasePart") then
			local view = source:Clone()
			prepare(view)
			view.Parent = newModel
			if source == frame then
				table.insert(tracked, { source = source, view = view })
				viewFrame, sourceFrame = view, source
			elseif source.Name == "Charm" then
				charm, swing = { source = source, view = view }, charmSwing(Charms.FirstPersonYaw, source:GetAttribute("Up") :: number?)
				view:RemoveTag("Charm")
				view.Size *= Charms.FirstPersonScale
			elseif source.Name == "Plate" then
				plate = { source = source, view = view };
				(view :: any).Gui.Enabled = true;
				(view :: any).Gui.PixelsPerStud /= Charms.FirstPersonScale
				view.Size *= Charms.FirstPersonScale
			else
				table.insert(gunParts, { source = source, view = view })
			end
		end
	end

	model, builtFor = newModel, character
	return true
end

-- An attachment's place on an arm part, at the size the arm is drawn.
local function onArm(character: Model, part: string, attachment: string): Vector3
	return ((character :: any)[part][attachment] :: Attachment).Position * Camera.FirstPersonArmScale
end

-- Where the smaller hand goes, so it still holds the gun: its grip stays where the full-size hand has it.
local function smallHand(character: Model, hand: CFrame): CFrame
	local grip = ((character :: any).RightHand.RightGripAttachment :: Attachment).Position
	return hand * CFrame.new(grip * (1 - Camera.FirstPersonArmScale))
end

-- The standing pose to begin with, from the Hold pose: a new character starts with a spawn move, which isn't it.
local function startRest(character: Model, head: BasePart): boolean
	local torso = character:FindFirstChild("UpperTorso")
	local held = Revolver.held(character)
	local neck, headNeck = torso and torso:FindFirstChild("NeckRigAttachment") :: Attachment?, head:FindFirstChild("NeckRigAttachment") :: Attachment?
	follow = 1 -- a spawn move is seen from its first frame
	if held == nil or neck == nil or headNeck == nil then return false end
	local headFromTorso = (neck.CFrame * headNeck.CFrame:Inverse()).Position
	for _, item in tracked do
		rest[item.source] = CFrame.new(-headFromTorso) * held[item.source.Name]
	end
	return true
end

-- The local player just fired: show the Fire animation's recoil fully while it plays.
function Viewmodel.fired()
	recoilUntil = os.clock() + Combat.FireAnimationLength
end

-- Where shot effects start in first person: the viewmodel's muzzle. nil when the viewmodel isn't shown.
function Viewmodel.muzzleCFrame(): CFrame?
	if model == nil or model.Parent == nil or viewFrame == nil or sourceFrame == nil then return nil end
	local muzzle = sourceFrame:FindFirstChild("Muzzle") :: Attachment?
	return if muzzle then viewFrame.CFrame * muzzle.CFrame else nil
end

-- The copy while it is on screen, for effects on it (AuraController).
function Viewmodel.shown(): Model?
	return if model and model.Parent then model else nil
end

-- Hide the viewmodel (third person, or no character).
function Viewmodel.hide()
	if model then
		model.Parent = nil
	end
	rest = {}
end

function Viewmodel.update(character: Model, cameraCFrame: CFrame, deltaTime: number)
	local stale = builtFor ~= character or sourceFrame == nil or not sourceFrame:IsDescendantOf(character)
	if stale and not build(character) then return end
	assert(model and viewFrame and sourceFrame)

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character:FindFirstChild("Head") :: BasePart?
	if root == nil or head == nil then return end
	local velocity = root.AssemblyLinearVelocity
	local standing = Vector2.new(velocity.X, velocity.Z).Magnitude < 1
	-- Rolling (plus a moment for the roll animation to fade out): the arm tumbles with the body, so the
	-- viewmodel ignores it completely and holds the standing pose.
	local abilityEndsAt = root:GetAttribute("AbilityEndsAt")
	local rolling = typeof(abilityEndsAt) == "number" and time() < abilityEndsAt + ROLL_SETTLE
	local ease = 1 - math.exp(-Camera.FirstPersonSwaySmoothing * deltaTime)
	local showingOff = Revolver.showingOff(character)
	local followTarget = if rolling then 0 elseif showingOff or os.clock() < recoilUntil then 1 else Camera.FirstPersonSway
	follow += (followTarget - follow) * (1 - math.exp(-RECOIL_BLEND_SPEED * deltaTime))

	-- Pose of each tracked part relative to the body: head position, character's facing. Looking up/down
	-- or turning changes the camera but not this, so the arm stays put on screen.
	local body = CFrame.new(head.Position) * root.CFrame.Rotation
	if next(rest) == nil and not startRest(character, head) then return end
	local shown: { [string]: CFrame }, still: { [string]: CFrame } = {}, {}
	for _, item in tracked do
		local current = body:ToObjectSpace(item.source.CFrame)
		local pose = rest[item.source] or current
		if standing and not rolling and not showingOff and os.clock() >= recoilUntil then
			-- Standing: ease toward the live pose (settles back after moving). Moving, rolling or recoiling: keep it.
			pose = pose:Lerp(current, ease)
		end
		rest[item.source] = pose
		still[item.source.Name], shown[item.source.Name] = pose, pose:Lerp(current, follow)
	end

	-- The standing pose puts the gun exactly in its place on screen; what the arm does from there is seen around it.
	local placed = PLACE * still.Frame:Inverse()
	for name in shown do
		still[name], shown[name] = placed * still[name], placed * shown[name]
	end

	-- The arm is smaller than the real one: put it together again from the hand to the shoulder, standing towards the elbow.
	local hand = smallHand(character, still.RightHand)
	local along = (Camera.FirstPersonElbow - hand * onArm(character, "RightHand", "RightWristRigAttachment")).Unit
	local back = -(hand.LookVector - along * hand.LookVector:Dot(along)).Unit
	local arm = CFrame.fromMatrix(Vector3.zero, along:Cross(back), along, back)
	shown.RightHand = smallHand(character, shown.RightHand)
	local function join(name: string, to: string, attachment: string)
		local rotation = shown[name].Rotation * still[name].Rotation:Inverse() * arm
		shown[name] = rotation + (shown[to] * onArm(character, to, attachment) - rotation * onArm(character, name, attachment))
	end
	join("RightLowerArm", "RightHand", "RightWristRigAttachment")
	join("RightUpperArm", "RightLowerArm", "RightElbowRigAttachment")

	for _, item in tracked do
		item.view.CFrame = cameraCFrame * shown[item.source.Name]
	end

	-- Hammer, cylinder and trigger keep their animated position relative to the gun's Frame.
	local frameCFrame = sourceFrame.CFrame
	for _, item in gunParts do
		local shift = if item.source.Name == "CharmBracket" then Charms.FirstPersonShift else CFrame.identity
		item.view.CFrame = viewFrame.CFrame * shift * frameCFrame:ToObjectSpace(item.source.CFrame)
	end

	if charm and swing then
		local loop = viewFrame.CFrame * Charms.FirstPersonShift * swing(viewFrame.CFrame, deltaTime)
		charm.view.CFrame = loop * smaller(charm.source.PivotOffset:Inverse())
		if plate then
			plate.view.CFrame = charm.view.CFrame * smaller(charm.source.CFrame:ToObjectSpace(plate.source.CFrame));
			(plate.view :: any).Gui.Kills.Text = (plate.source :: any).Gui.Kills.Text
		end
	end

	model.Parent = Workspace.CurrentCamera
end

return Viewmodel

