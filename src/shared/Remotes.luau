--!strict
-- Every RemoteEvent in the game is named here. The server creates them; the client waits for them.
-- Add a name to NAMES when a system needs one. Remotes.get errors on a name that isn't listed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES: { string } = {
	"ShotFired", -- server -> all clients: (shooter, hitPosition, hitNormal?, hitPart?) for shot effects
	"Eliminated", -- server -> all clients: (killer, victim, deathName) deathName = the killer's equipped death (DeathController)
	"Medals", -- server -> the killer: (ids) the medals the kill earned (Config/Medals), rarest first (MedalService).
	"ShotReport", -- client -> server: (data) when your shot fired, your gun position and where you saw others. Checked by ShotService; never names a hit.
	"HitDebugReport", -- client -> server, developer-only diagnostics (Config/HitDebug): (kind, data). Never affects outcomes.
	"HitDebugLog", -- server -> one client, developer-only: (line) a diagnostics line to print in the tester's own Output.
	"Arrived", -- client -> server: (touch) right after joining: whether this is a phone or tablet. Decides which server they play in (ArrivalService).
	"Loaded", -- client -> server: () the saloon is there, once after joining. Only then a player is put in a match (SpawnService).
	"MapReady", -- client -> server: () the map is there and you stand on it. The match starts for everyone once all have said so (RoundService).
	"Play", -- client -> server: () join the match that is running, for someone who joined the game during it, or was in a menu when it started. Checked by SpawnService, answered through player.Team.
	"LeaveMatch", -- client -> server: () back to the saloon in the middle of a match. Checked by SpawnService, answered through player.Team.
	"InMenu", -- client -> server: (open) you opened a menu, or closed the last one (MenuController). A match doesn't pull you out of it (SpawnService).
	"SaveSettings", -- client -> server: (settings) everything in the Settings menu, by name (Config/Settings); checked by SettingsService.
	"MapVote", -- client -> server: (option) a vote for one of the cards, a map with a mode (Round.option), offered in ReplicatedStorage.Round (MapService).
	"Equip", -- client -> server: (tab, itemName) tab "Revolvers" or "Eliminations"; checked by LoadoutService. Answered through the player attributes EquippedRevolvers / EquippedEliminations.
	"HangCharm", -- client -> server: (gun, charm) the charm to hang from one of your guns, "" for none; checked by MasteryService. Answered through Shared/Mastery.
	"OpenCase", -- client -> server: (caseId, method, requestId, count?) method "Owned"; checked by CaseService.
	"CaseOpened", -- server -> one client: (requestId, openings?, problem?) the saved results of OpenCase (a list), or why there are none.
	"CaseState", -- server -> one client: (cases, skins) how many of each case the player owns, and the skins won. On join and after every change.
	"SellGun", -- client -> server: (skin) one extra copy of a gun for Stars; checked by CaseService. Answered through Shared/Owned and the player attribute Stars.
	"Trade", -- both ways: (action, ...) everything about trading guns; the lists of actions are in TradeService, which checks every one.
	"Gift", -- both ways: (action, ...) everything about giving something from the shop; the lists of actions are in GiftService, which checks every one.
	"Party", -- both ways: (action, ...) everything about parties; the lists of actions are in PartyService, which checks every one.
	"PunchCard", -- client -> server: () today's punch on the daily punch card; checked by CaseService. Answered through the player attributes PunchDay and Punches.
	"BuyCase", -- client -> server: (caseId) one case for Stars; checked by CaseService. Answered through CaseState and the player attribute Stars.
	"ShopOpened", -- client -> server: () you opened the shop. Only counted (FunnelService).
	"BuyItem", -- client -> server: (id) something of Shared/Products for Robux, or a death for Stars; checked by ShopService.
	"Bought", -- server -> one client: (id, problem?, test?) it is yours now, or why not. test = a pretend purchase in Studio.
	"RedeemCode", -- client -> server: (text) a code typed in the Settings menu; checked by CodeService.
	"CodeResult", -- server -> one client: (worked, message) the answer to RedeemCode, ready to show.
	"BotChat", -- server -> clients who may chat: (bot, text) one of the fixed lines in Config/BotPeople.
	"SetBots", -- client -> server, the owner only (Shared/Admin): (count) at most this many bots, "Fill", or "ShowPaths" / "HidePaths" for what they are doing (BotService).
	"GiveCases", -- client -> server, the owner only: () every gun out of a case, a few of every case and some Stars, to test.
	"ResetCases", -- client -> server, the owner only: () forget cases, skins won from them, level, Stars, quests and the punch card, to test again. What was bought with Robux by name stays.
}

local folder: Folder
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

local Remotes = {}

function Remotes.get(name: string): RemoteEvent
	assert(table.find(NAMES, name), `Unknown remote "{name}": add it to NAMES in Remotes.luau`)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
