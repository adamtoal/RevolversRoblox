--!strict
-- What an item costs in Robux for this player: Roblox's own price once it has been looked up (it can differ per country),
-- the one from the config until then. `changed` fires when a real price came in.

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Products") :: ModuleScript) :: any

local real: { [string]: number } = {}
local event = Instance.new("BindableEvent")

for id, item in Products.items do
	if item.product == 0 and item.pass == nil then continue end
	task.spawn(function()
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, item.pass or item.product, if item.pass then Enum.InfoType.GamePass else Enum.InfoType.Product)
		if ok and type(info.PriceInRobux) == "number" then
			real[id] = info.PriceInRobux
			event:Fire()
		end
	end)
end

local RobuxPrice = {}
RobuxPrice.changed = event.Event

function RobuxPrice.text(id: string): string
	local price = tostring(real[id] or Products.items[id].robux):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return utf8.char(0xE002) .. " " .. price
end

return RobuxPrice
