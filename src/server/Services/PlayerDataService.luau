--!strict
-- Saves and loads each player's data in a DataStore (Config/Data). Only this module touches DataStores;
-- everyone else reads and changes the in-memory copy through get/set.
--   Key: "User_<UserId>", with the user ID attached to every write (right-to-be-forgotten).
--   Record: { version, data = { equipped = { Revolvers, Eliminations }, owned?, openings?, cases? (CaseService), progress? (ProgressService), guns? (MasteryService), receipts? (ShopService), settings? (SettingsService), codes? (CodeService), trades? (TradeGuns), gifting?, presents? (GiftService), funnel? (FunnelService) }, lock = { server, at }? }
--   Session safety: loading claims the record for this server (lock); a record claimed by another
--     server is not loaded until that server releases it or its claim goes stale (Data.LockTimeout).
--     Autosaves renew the claim; leaving and shutting down save and release it. A save never overwrites
--     a record another server has claimed since.
--   If loading fails (DataStores down, or the record stays claimed), the player plays on defaults and
--     nothing is ever saved for them in this session, so their saved data is never overwritten.
--   Trades change two records at once, so each has one of its own that says whether it happened (decide), in the store
--     Data.TradeStoreName. Loading finishes any trade a server died in the middle of (TradeGuns).
--   Gifts wait in a record of their own per player (store Data.GiftStoreName, same key), because their data may be claimed by another
--     server or nobody: { gifts = { Gift }, done = { id } }. Each has the ID of its purchase, so it is put in once and taken out once.
-- Every DataStore call is retried with backoff. UpdateAsync transforms stay pure (they can run twice).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Data = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Data") :: ModuleScript)
local ArrivalService = require(script.Parent:WaitForChild("ArrivalService") :: ModuleScript)
local TradeGuns = require(script.Parent.Parent:WaitForChild("TradeGuns") :: ModuleScript)

export type Profile = {
	data: { [string]: any },
	saving: boolean, -- false when loading failed: this session never writes
	ready: boolean, -- load finished (successfully or not)
	dirty: boolean,
	writing: boolean, -- a save is on its way
}

local PlayerDataService = {}

-- In Studio JobId is empty; a random ID still tells two Studio sessions apart.
local SERVER_ID = if game.JobId ~= "" then game.JobId else "Studio-" .. HttpService:GenerateGUID(false)

local store: DataStore? = nil
local tradeStore: DataStore? = nil
local giftStore: DataStore? = nil
local profiles: { [Player]: Profile } = {} -- plain table, cleared on leave (Roblox can drop weak Instance keys early)
local loadedCallbacks: { (Player, Profile) -> () } = {}
local leaving: { [number]: number } = {} -- last saves of players who left that are still on their way, by user ID
local shuttingDown = false

local function deepCopy<T>(value: T): T
	if type(value) ~= "table" then return value end
	local copy = {}
	for k, v in value :: any do
		copy[k] = deepCopy(v)
	end
	return copy :: any
end

local function defaults(): { [string]: any }
	return { equipped = deepCopy(Data.DefaultEquipped) }
end

local function keyFor(player: Player): string
	return Data.KeyPrefix .. player.UserId
end

-- Calls fn until it succeeds, waiting longer each time. Returns whether it succeeded.
local function withRetry(attempts: number, what: string, fn: () -> ()): boolean
	local delaySeconds = Data.RetryDelay
	for attempt = 1, attempts do
		local ok, problem = pcall(fn)
		if ok then return true end
		warn(`[PlayerDataService] {what} failed ({attempt}/{attempts}): {problem}`)
		if attempt < attempts then
			task.wait(delaySeconds)
			delaySeconds = math.min(delaySeconds * 2, Data.MaxRetryDelay)
		end
	end
	return false
end

local function claimedByOther(record: any, now: number): boolean
	local lock = type(record) == "table" and record.lock
	return type(lock) == "table" and lock.server ~= SERVER_ID and type(lock.at) == "number" and now - lock.at < Data.LockTimeout
end

-- Brings an old record up to Data.Version. Add a step here whenever the saved shape changes.
local function migrate(record: any): any
	if type(record) ~= "table" or type(record.data) ~= "table" then
		return { version = Data.Version, data = defaults() }
	end
	record.version = if type(record.version) == "number" then record.version else 1
	return record
end

-- Settles a trade for good, whoever asks first: with a record it happened, without one it is cancelled from now on. Everyone who
-- asks gets the same answer, on any server. nil when the DataStore doesn't answer: then nobody knows yet, so change nothing.
function PlayerDataService.decide(id: string, record: any?, userIds: { number }?): any?
	local answer: any = nil
	local ok = tradeStore ~= nil and withRetry(Data.SaveAttempts, `Trade {id}`, function()
		(tradeStore :: DataStore):UpdateAsync(id, function(old: any)
			answer = old or record or { cancelled = true }
			if old ~= nil then return nil end -- already decided
			return answer, userIds
		end)
	end)
	return if ok then answer else nil
end

-- Once both players' data has been saved with the trade in it, its record is no longer needed.
function PlayerDataService.forgetTrade(id: string)
	if tradeStore then
		withRetry(1, `Forgetting trade {id}`, function() (tradeStore :: DataStore):RemoveAsync(id) end)
	end
end

-- What is saved for anyone, here or not. Only to look at. ok is false when the DataStore doesn't answer.
function PlayerDataService.peek(userId: number): (boolean, any?)
	local record: any = nil
	local ok = store ~= nil and withRetry(2, `Looking at {userId}`, function() record = (store :: DataStore):GetAsync(Data.KeyPrefix .. userId) end)
	return ok, if type(record) == "table" then record.data else nil
end

-- Puts a gift ({ id, ... }) in someone's record, once however often it is called. True when it is safely there.
function PlayerDataService.putGift(userId: number, gift: any): boolean
	return giftStore ~= nil and withRetry(Data.SaveAttempts, `Gift {gift.id}`, function()
		(giftStore :: DataStore):UpdateAsync(Data.KeyPrefix .. userId, function(old: any)
			local record = if type(old) == "table" then deepCopy(old) else { gifts = {}, done = {} }
			if table.find(record.done, gift.id) then return nil end
			for _, other in record.gifts do if other.id == gift.id then return nil end end
			table.insert(record.gifts, gift)
			return record, { userId }
		end)
	end)
end

-- The gifts that wait for someone; nil when the DataStore doesn't answer.
function PlayerDataService.gifts(userId: number): { any }?
	local record: any = nil
	local ok = giftStore ~= nil and withRetry(2, `Gifts for {userId}`, function() record = (giftStore :: DataStore):GetAsync(Data.KeyPrefix .. userId) end)
	if not ok then return nil end
	return if type(record) == "table" then record.gifts else {}
end

-- These are in the player's saved data now.
function PlayerDataService.forgetGifts(userId: number, ids: { string }, history: number)
	if giftStore == nil then return end
	withRetry(Data.SaveAttempts, `Taking gifts of {userId}`, function()
		(giftStore :: DataStore):UpdateAsync(Data.KeyPrefix .. userId, function(old: any)
			if type(old) ~= "table" then return nil end
			local record = { gifts = {}, done = deepCopy(old.done) }
			for _, gift in old.gifts do
				if not table.find(ids, gift.id) then table.insert(record.gifts, gift) elseif not table.find(record.done, gift.id) then table.insert(record.done, gift.id) end
			end
			while #record.done > history do table.remove(record.done, 1) end
			return record, { userId }
		end)
	end)
end

local function load(player: Player, profile: Profile)
	while leaving[player.UserId] do task.wait() end -- back on the same server before their last save landed
	local loaded: { [string]: any }? = nil
	local ok = false
	if store then
		local key = keyFor(player)
		for attempt = 1, Data.LoadAttempts do
			local claimed = false
			ok = withRetry(1, `Loading {player.Name}`, function()
				(store :: DataStore):UpdateAsync(key, function(old: any)
					local now = os.time()
					claimed, loaded = false, nil
					if claimedByOther(old, now) then
						claimed = true
						return nil -- leave it alone
					end
					local record = migrate(deepCopy(old))
					record.lock = { server = SERVER_ID, at = now }
					loaded = deepCopy(record.data)
					return record, { player.UserId }
				end)
			end)
			if ok and not claimed then break end
			ok = false
			if claimed then
				warn(`[PlayerDataService] {player.Name}'s data is still claimed by another server ({attempt}/{Data.LoadAttempts})`)
			end
			if attempt < Data.LoadAttempts and player.Parent then
				task.wait(math.min(Data.RetryDelay * 2 ^ (attempt - 1), Data.MaxRetryDelay))
			end
		end
	end

	if ok and loaded then
		-- Trades a server died in the middle of. One that can't be looked up now counts as a failed load: guns must never be guessed.
		for id in table.clone(loaded.trades or {}) do
			local record = PlayerDataService.decide(id)
			if record == nil then
				ok = false
				break
			end
			TradeGuns.settle(loaded, id, record, player.UserId)
			print(`[PlayerDataService] Finished trade {id} for {player.Name}: {if record.cancelled then "it never happened" else "it happened"}`)
		end
	end

	if ok and loaded then
		profile.data = loaded
		profile.saving = true
	else
		warn(`[PlayerDataService] Couldn't load {player.Name}'s data: playing on defaults, and nothing will be saved this session`)
	end
	profile.ready = true
end

-- Writes the profile. release = also give up this server's claim (leaving, shutdown).
local function write(player: Player, profile: Profile, release: boolean): boolean
	if not profile.saving or store == nil then return false end
	local data = deepCopy(profile.data)
	local key = keyFor(player)
	local takenOver = false
	local ok = withRetry(Data.SaveAttempts, `Saving {player.Name}`, function()
		(store :: DataStore):UpdateAsync(key, function(old: any)
			local now = os.time()
			takenOver = false
			-- Only write while this server's claim is on the record. Otherwise another server took it over
			-- after ours went stale (its copy is newer), or the record was deleted: never overwrite either.
			local lock = type(old) == "table" and old.lock
			if type(lock) ~= "table" or lock.server ~= SERVER_ID then
				takenOver = true
				return nil
			end
			local record = migrate(deepCopy(old))
			record.data = data
			record.version = Data.Version
			record.lock = if release then nil else { server = SERVER_ID, at = now }
			return record, { player.UserId }
		end)
	end)
	if takenOver then
		warn(`[PlayerDataService] {player.Name}'s data was claimed by another server; this server stops saving it`)
		profile.saving = false
		return false
	end
	if ok then
		profile.dirty = false
	end
	return ok
end

-- One save at a time per player, so a retried older copy can never land on top of a newer one.
local function save(player: Player, profile: Profile, release: boolean): boolean
	while profile.writing do task.wait() end
	profile.writing = true
	local ok = write(player, profile, release)
	profile.writing = false
	return ok
end

-- The player's profile once loaded, or nil (still loading, or gone).
function PlayerDataService.get(player: Player): Profile?
	local profile = profiles[player]
	return if profile and profile.ready then profile else nil
end

-- Marks the profile changed; it's written by the next autosave, or when the player leaves.
function PlayerDataService.markDirty(player: Player)
	local profile = profiles[player]
	if profile then
		profile.dirty = true
	end
end

-- Saves right away. Returns true once the profile, as it was when this was called or newer, is in the DataStore. Yields.
function PlayerDataService.saveNow(player: Player): boolean
	local profile = PlayerDataService.get(player)
	return profile ~= nil and save(player, profile, false)
end

-- Runs for each player once their data has loaded (or failed to and fell back to defaults).
function PlayerDataService.onLoaded(callback: (Player, Profile) -> ())
	table.insert(loadedCallbacks, callback)
	for player, profile in profiles do
		if profile.ready then
			task.spawn(callback, player, profile)
		end
	end
end

local function onPlayerAdded(player: Player)
	if not ArrivalService.stays(player) then return end
	local profile: Profile = { data = defaults(), saving = false, ready = false, dirty = false, writing = false }
	profiles[player] = profile
	load(player, profile)
	if player.Parent == nil then
		-- Left while loading (onPlayerRemoving skipped them): hand the claim straight back.
		save(player, profile, true)
		profiles[player] = nil
		return
	end
	for _, callback in loadedCallbacks do
		task.spawn(callback, player, profile)
	end

	-- Autosave, staggered by user ID so players don't all save on the same frame.
	task.wait(player.UserId % Data.AutosaveInterval)
	while player.Parent and profiles[player] == profile and not shuttingDown do
		save(player, profile, false)
		task.wait(Data.AutosaveInterval)
	end
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	-- Still loading: onPlayerAdded saves and releases it when the load finishes.
	if profile == nil or not profile.ready then return end
	if not shuttingDown then
		local userId = player.UserId
		leaving[userId] = (leaving[userId] or 0) + 1
		save(player, profile, true)
		leaving[userId] = if leaving[userId] > 1 then leaving[userId] - 1 else nil
	end
	profiles[player] = nil
end

function PlayerDataService.start()
	local ok, problem = pcall(function()
		store = DataStoreService:GetDataStore(Data.StoreName)
		tradeStore = DataStoreService:GetDataStore(Data.TradeStoreName)
		giftStore = DataStoreService:GetDataStore(Data.GiftStoreName .. (if RunService:IsStudio() then "Studio" else "")) -- a test gift never reaches a real player
	end)
	if not ok then
		warn(`[PlayerDataService] No DataStore ({problem}); in Studio, turn on Game Settings > Security > Enable Studio Access to API Services`)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	game:BindToClose(function()
		shuttingDown = true
		local pending = 0
		for player, profile in profiles do
			if profile.ready then
				pending += 1
				task.spawn(function()
					save(player, profile, true)
					pending -= 1
				end)
			end
		end
		local started = os.clock()
		local limit = if RunService:IsStudio() then math.min(Data.ShutdownWait, 5) else Data.ShutdownWait
		while pending > 0 and os.clock() - started < limit do
			task.wait()
		end
	end)
end

return PlayerDataService
