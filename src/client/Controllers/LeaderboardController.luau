--!strict
-- The stage in the saloon (Workspace.Lobby.Leaderboards, one model per list of Config/Leaderboards): fills the boards, with your own place at the
-- bottom, and puts the best player of each on their plinth, in the outfit and with the gun they have equipped. The lists come from LeaderboardService.
-- Someone who is here shows what they wear right now; for anyone else it is what was saved when the list was made.
-- Only there while this player is in the saloon.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Leaderboards") :: ModuleScript) :: any
local armedFigure = require(Ui:WaitForChild("ArmedFigure") :: ModuleScript) :: any
local inLobby = require(Ui:WaitForChild("InLobby") :: ModuleScript) :: any
local WinnerRig = require(Ui:WaitForChild("WinnerRig") :: ModuleScript) :: any

local LOOK_EVERY = 1 -- seconds between looking whether anything changed
local HIP_HEIGHT = 3.17 -- from the soles to the HumanoidRootPart
local NOBODY, NO_PLACE = "Could be you", "-"

type Figure = { key: string, character: Model, rig: any }

local LeaderboardController = {}

local me = Players.LocalPlayer
local figures: { [string]: Figure } = {}

local function commas(number: number): string
	local text = tostring(number)
	local count = 1
	while count > 0 do text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2") end
	return text
end

local function own(id: string): number
	if id == "Wins" then return (me:GetAttribute("Wins") or 0) :: number end
	local kills, guns = 0, me:FindFirstChild("Mastery")
	for _, gun in if guns then guns:GetChildren() else {} do
		if gun:IsA("IntValue") then kills += gun.Value end
	end
	return kills
end

-- Secret guns are never shown here: who sees them doesn't own them.
local function shownGun(gun: any): any
	local model = type(gun) == "string" and (ReplicatedStorage :: any).Assets.Revolvers:FindFirstChild(gun)
	return if model and model:GetAttribute("Rarity") == "Secret" then Config.InsteadOfSecret else gun
end

-- Outfit and gun of someone in a list.
local function wears(row: any): (any, any, Player?)
	local here = Players:GetPlayerByUserId(row.id)
	if here and here:GetAttribute("Level") then return here:GetAttribute("EquippedCharacters"), shownGun(here:GetAttribute("EquippedRevolvers")), here end -- Level: their data is there
	return row.outfit, shownGun(row.gun), nil
end

local function takeDown(id: string)
	local figure = figures[id]
	if figure then figure.character:Destroy() end
	figures[id] = nil
end

local function stand(board: any, place: any, row: any?)
	place.Plate.Gui.Player.Text = if row then row.name else NOBODY
	place.Body.CanCollide = row ~= nil
	if row == nil then return takeDown(board.Id) end
	local outfit, gun, here = wears(row)
	local key = `{row.id} {outfit} {gun}`
	if figures[board.Id] and figures[board.Id].key == key then return end
	takeDown(board.Id)
	local at = place.Stand.CFrame
	local character, motor = armedFigure(outfit, board.Side, gun, at * CFrame.new(0, HIP_HEIGHT, 0), here)
	character.Name = "BestPlayer"
	local moves = {}
	moves[board.Pose] = { { 0, 0, "lin", Config.Poses[board.Pose] } }
	local rig = WinnerRig.new(character, motor, { Moves = moves, Fire = {} }, board.Pose, at, Vector3.new(0, HIP_HEIGHT, 0), 0)
	figures[board.Id] = { key = key, character = character, rig = rig }
	rig.pose(0)
	character.Parent = place
end

local function face(image: ImageLabel, outfit: any)
	local index = (table.find(Config.Faces, outfit) or 1) - 1
	image.Image, image.ImageRectSize = Config.FaceImage, Vector2.one * Config.FaceSize
	image.ImageRectOffset = Vector2.new(index % Config.FaceColumns, index // Config.FaceColumns) * Config.FaceSize
end

local function draw(stage: any, lists: any)
	for _, board in Config.Boards do
		local place = stage:WaitForChild(board.Id)
		local list = lists[board.Id] or { rows = {}, ids = {} }
		local sign = place.Face.Gui.Board
		for i = 1, Config.Rows do
			local line, row = sign[`Row{i}`], list.rows[i]
			line.Place.Text = tostring(i)
			line.Player.Text = if row then row.name else NO_PLACE
			line.Score.Text = if row then commas(row.score) else ""
			line.Face.Visible = row ~= nil
			if row then face(line.Face, (wears(row))) end
		end
		local score = own(board.Id)
		local index = table.find(list.ids, me.UserId)
		sign.You.Player.Text, sign.You.Score.Text = "You", commas(score)
		sign.You.Place.Text = if index then tostring(index) elseif score > 0 and #list.ids >= Config.Ranked then `{Config.Ranked}+` else NO_PLACE
		stand(board, place, list.rows[1])
	end
end

function LeaderboardController.start()
	local stage = Workspace:WaitForChild("Lobby"):WaitForChild("Leaderboards")
	local value = ReplicatedStorage:WaitForChild("Leaderboards") :: StringValue
	RunService.PreSimulation:Connect(function()
		for _, figure in figures do figure.rig.pose(os.clock()) end
	end)
	local text, lists = "", {}
	while true do
		if value.Value ~= text then text, lists = value.Value, HttpService:JSONDecode(value.Value).lists end
		if inLobby() then
			draw(stage, lists)
		else
			for _, board in Config.Boards do takeDown(board.Id) end
		end
		task.wait(LOOK_EVERY)
	end
end

return LeaderboardController
