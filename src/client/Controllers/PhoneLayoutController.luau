--!strict
-- Fits the full-screen menus on phones. The numbers live on the hand-built UI in Studio, as attributes:
--   PhonePosition, PhoneSize (UDim2): used instead of its own on a screen lower than PHONE_HEIGHT.
--   Topbar: what to do when it lies under Roblox's own buttons in the top left corner: "Move" right, "Shrink" from the left, or "Hide".
-- The HUD, the scoreboard, the map vote and the winner screen fit themselves.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local PHONE_HEIGHT = 560
local GAP = 8 -- pixels right of Roblox's buttons
local SCREENS = { "Loadout", "Cases", "LevelRewards", "GunMastery", "Trade", "Party", "Settings" }

local PhoneLayoutController = {}

type Item = { object: GuiObject, position: UDim2, size: UDim2 }

local function fit(gui: ScreenGui, items: { Item })
	local phone = gui.AbsoluteSize.Y < PHONE_HEIGHT
	local free = GuiService.TopbarInset
	for _, item in items do
		local object = item.object
		object.Position = phone and object:GetAttribute("PhonePosition") or item.position
		object.Size = phone and object:GetAttribute("PhoneSize") or item.size
		local way = object:GetAttribute("Topbar")
		if way == nil then continue end
		-- The top bar ends at 0: positions are measured from below it.
		local under = if object.AbsolutePosition.Y < -GAP then math.max(free.Min.X + GAP - object.AbsolutePosition.X, 0) else 0
		if way == "Hide" then
			object.Visible = under == 0
		else
			object.Position += UDim2.fromOffset(under, 0)
			if way == "Shrink" then object.Size -= UDim2.fromOffset(under, 0) end
		end
	end
end

function PhoneLayoutController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, name in SCREENS do
		local gui = playerGui:WaitForChild(name) :: ScreenGui
		local items: { Item } = {}
		for _, object in gui:GetDescendants() do
			if object:IsA("GuiObject") and (object:GetAttribute("PhonePosition") or object:GetAttribute("PhoneSize") or object:GetAttribute("Topbar")) then
				table.insert(items, { object = object, position = object.Position, size = object.Size })
			end
		end
		local function again() fit(gui, items) end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(again)
		gui:GetPropertyChangedSignal("Enabled"):Connect(again)
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(again)
		again()
	end
end

return PhoneLayoutController
