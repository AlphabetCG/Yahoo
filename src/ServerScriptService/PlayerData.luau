-- PlayerData: loads and saves every player's profile (settings, gems, units, items, stats)
-- in a DataStore, and hands out rewards / summons. Used by GameServer.
--
-- Profile layout (Version 2, saved as one table under "Player_<UserId>"):
--   Settings  = { AlwaysHealthBars = bool, AutoSkip = bool, SkipTraitAnim = bool }
--   Gems      = number
--   Gold      = number                             (earned by selling units)
--   Progress  = { [stageId] = true }               (stages cleared; Story stages unlock in order)
--   Units     = { [uid] = { Id, Name, Level, XP, Trait, Artifact, Locked, Obtained } }   (one entry per owned unit)
--   Artifacts = { [id] = { Id, Rarity, Stat, Value, Obtained } }   (Config.Artifacts; a unit's Artifact = an id)
--   TraitRolls = number                            (trait rolls done)
--   Loadout   = { uid or "", ... }                   (Config.LoadoutSlots entries; "" = empty slot)
--   Items     = { [itemKey] = amount }              (keys come from Config.Materials)
--   Summon    = { Total, Pity = { [bannerId] = { [rarity] = pulls } } }
--   Daily     = { Streak, LastClaimDay }
--   Index     = { Units, Artifacts, Claimed }       (everything ever owned, see Config.Index)
--   Quests    = { Daily = { Period, Progress, Claimed }, Weekly = ... }   (see Config.Quests)
--   Purchases = { [purchaseId] = os.time() }        (receipt idempotency)
--   Flags     = { StarterPack = bool }               (one-time products already bought)
--   Codes     = { [CODE] = os.time() }               (codes already redeemed, see the Codes module)
--   Stats     = { StagesCleared, BossesKilled, Kills, Summons, RobuxSpent, FirstJoin }
-- The saved copy also carries Lock = { JobId, Time }: the session lock (never kept in memory).
--
-- To add a new setting: add it to defaultProfile() and to SETTING_TYPES below.
-- To change the layout: bump PROFILE_VERSION and add a MIGRATIONS[oldVersion] function.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local RateLimit = require(script.Parent:WaitForChild("RateLimit"))
local Banners = require(script.Parent:WaitForChild("Banners"))
local Codes = require(script.Parent:WaitForChild("Codes"))

local STORE_NAME = "PlayerData_v1" -- same store as before: v1 saves are migrated in place
local PROFILE_VERSION = 2
local AUTOSAVE_SECONDS = 60      -- every loaded profile is written this often (also refreshes the lock)
local MIN_SAVE_GAP = 7           -- DataStore allows one write per key about every 6 seconds
local LOCK_STALE_SECONDS = 180   -- a lock not refreshed for this long belongs to a dead server
local LOCK_WAIT_TRIES = 6        -- how often to retry while another server holds the lock...
local LOCK_WAIT_SECONDS = 5      -- ...and how long to wait between tries
local IS_STUDIO = RunService:IsStudio()
local JOB_ID =(game.JobId ~= "" and game.JobId) or ("studio-" .. HttpService:GenerateGUID(false))

local SETTING_TYPES = {
	AlwaysHealthBars = "boolean",
	AutoSkip = "boolean",
	SkipTraitAnim = "boolean",
}

-- tables whose keys are open-ended (reconcile must not fill them with defaults)
local OPEN_TABLES = { Units = true, Items = true, Loadout = true, Codes = true, Purchases = true, Pity = true, Progress = true, Artifacts = true }

-- GetDataStore throws in a place that was never published to Roblox: then everyone plays without saving
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeOk then
	warn("PlayerData: no DataStore (" .. tostring(store) .. "). Publish the place (File > Publish to Roblox) "
		.. "and turn on Game Settings > Security > Enable Studio Access to API Services to save progress. "
		.. "Playing without saving for now.")
	store = nil
end

local PlayerData = {}
local profiles = {}   -- [player] = profile
local loadFailed = {} -- [player] = true when the saved data could not be read or is locked (we never save then)
local dirty = {}      -- [player] = true when there is something new to save
local lastSave = {}   -- [player] = os.clock() of the last save
local saving = {}     -- [player] = true while a save is running
local remotes = {}    -- filled by PlayerData.init
local loadedCallbacks = {}

local function deepCopy(t)
	if typeof(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = deepCopy(v) end
	return c
end

-- ===== unit instances =====
local function newUnitId(units)
	local id
	repeat
		id = "u_" .. HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 12):lower()
	until units[id] == nil
	return id
end

local function newUnit(units, unitName)
	local id = newUnitId(units)
	local unit = {
		Id = id,
		Name = unitName,
		Level = 1,
		XP = 0,
		Trait = nil,
		Locked = false,
		Obtained = os.time(),
	}
	units[id] = unit
	return unit
end

-- unit storage of this player (the Storage gamepass adds Config.Monetization.StorageBonus)
local function maxUnits(player)
	return Config.MaxUnitsOwned + (player:GetAttribute("Pass_Storage") and Config.Monetization.StorageBonus or 0)
end

local function countUnits(units, unitName)
	local total, ofName = 0, 0
	for _, u in pairs(units) do
		total += 1
		if u.Name == unitName then ofName += 1 end
	end
	return total, ofName
end

-- ===== loadout =====
-- Loadout is always an array of Config.LoadoutSlots strings: a unit id, or "" for an empty slot
-- (no holes, so it saves to the DataStore and travels over remotes cleanly).
-- A loadout holds at most ONE copy of each unit type (no two Herobrines).
local function normalizeLoadout(profile)
	local old = typeof(profile.Loadout) == "table" and profile.Loadout or {}
	local seenNames = {}
	local loadout = {}
	for slot = 1, Config.LoadoutSlots do
		local uid = old[slot]
		local unit = typeof(uid) == "string" and profile.Units[uid]
		if not unit or seenNames[unit.Name] then uid = "" end
		if uid ~= "" then seenNames[unit.Name] = true end
		loadout[slot] = uid
	end
	profile.Loadout = loadout
end

-- the slot holding another copy of unit type `name` (nil if none)
local function slotOfType(profile, name, exceptUid)
	for slot, id in ipairs(profile.Loadout) do
		local unit = id ~= exceptUid and profile.Units[id]
		if unit and unit.Name == name then return slot end
	end
	return nil
end

local function loadoutSlotOf(profile, uid)
	for slot, id in ipairs(profile.Loadout) do
		if id == uid then return slot end
	end
	return nil
end

local function firstEmptySlot(profile)
	for slot, id in ipairs(profile.Loadout) do
		if id == "" then return slot end
	end
	return nil
end

-- the best copy of a unit type: highest level, then the oldest
local function betterCopy(a, b)
	if a.Level ~= b.Level then return a.Level > b.Level end
	return (a.Obtained or 0) < (b.Obtained or 0)
end

-- Puts the best copy of every unit type that isn't equipped yet into the empty slots, rarest first.
local function fillLoadout(profile)
	local equippedNames = {}
	for _, uid in ipairs(profile.Loadout) do
		if uid ~= "" then equippedNames[profile.Units[uid].Name] = true end
	end
	local best = {}
	for _, u in pairs(profile.Units) do
		if Config.Units[u.Name] and not equippedNames[u.Name] and (not best[u.Name] or betterCopy(u, best[u.Name])) then
			best[u.Name] = u
		end
	end
	local list = {}
	for _, u in pairs(best) do table.insert(list, u) end
	table.sort(list, function(a, b)
		local ra, rb = Config.RarityOf(a.Name).Order, Config.RarityOf(b.Name).Order
		if ra ~= rb then return ra > rb end
		return a.Name < b.Name
	end)
	for _, u in ipairs(list) do
		local slot = firstEmptySlot(profile)
		if not slot then break end
		profile.Loadout[slot] = u.Id
	end
end

-- ===== unit leveling =====
-- Adds XP to a unit copy, levelling it up (capped by its rarity). Returns the number of levels gained.
local function addXp(unit, xp)
	local maxLevel = Config.MaxUnitLevel(unit.Name)
	if unit.Level >= maxLevel then
		unit.XP = 0
		return 0
	end
	unit.XP = (unit.XP or 0) + math.max(0, math.floor(xp))
	local gained = 0
	while unit.Level < maxLevel and unit.XP >= Config.XpToNext(unit.Level) do
		unit.XP -= Config.XpToNext(unit.Level)
		unit.Level += 1
		gained += 1
	end
	if unit.Level >= maxLevel then unit.XP = 0 end
	return gained
end

-- XP still needed to reach the level cap
local function xpToCap(unit)
	local maxLevel = Config.MaxUnitLevel(unit.Name)
	local need = 0
	for level = unit.Level, maxLevel - 1 do need += Config.XpToNext(level) end
	return math.max(0, need - (unit.XP or 0))
end

-- ===== weighted rolls (traits, artifacts) =====
local rng = Random.new()

-- a key of `list` picked by `weightOf(key)`; `allow(key)` (optional) filters the keys
local function weightedPick(list, weightOf, allow)
	local total = 0
	for _, key in ipairs(list) do
		if not allow or allow(key) then total += weightOf(key) end
	end
	local roll = rng:NextNumber() * total
	local last = nil
	for _, key in ipairs(list) do
		if not allow or allow(key) then
			last = key
			roll -= weightOf(key)
			if roll <= 0 then return key end
		end
	end
	return last
end

-- ===== artifacts (Config.Artifacts) =====
local function countArtifacts(profile)
	local n = 0
	for _ in pairs(profile.Artifacts) do n += 1 end
	return n
end

-- Rolls a new artifact into the profile (rarity by weight, any stat). nil when storage is full.
local function newArtifact(profile)
	local A = Config.Artifacts
	if countArtifacts(profile) >= A.MaxOwned then return nil end
	local rarity = weightedPick(A.RarityOrder, function(r) return A.Rarities[r].Weight end)
	local stat = A.StatOrder[rng:NextInteger(1, #A.StatOrder)]
	local id
	repeat
		id = "a_" .. HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 10):lower()
	until profile.Artifacts[id] == nil
	local artifact = {
		Id = id, Rarity = rarity, Stat = stat,
		Value = math.floor(A.Stats[stat].Base * A.Rarities[rarity].Mult * 1000 + 0.5) / 1000,
		Obtained = os.time(),
	}
	profile.Artifacts[id] = artifact
	return artifact
end

-- the unit copy wearing this artifact (nil if none)
local function wearerOf(profile, artifactId)
	for _, u in pairs(profile.Units) do
		if u.Artifact == artifactId then return u end
	end
	return nil
end

-- a reward table ({ Gems, Items }) given `mult` times (rounded down, at least 1 of each item)
local function grantBundle(profile, bundle, mult)
	mult = mult or 1
	local given = { Gems = 0, Items = {} }
	if bundle.Gems then
		given.Gems = math.floor(bundle.Gems * mult)
		profile.Gems += given.Gems
	end
	for key, n in pairs(bundle.Items or {}) do
		if Config.Materials[key] then
			local amount = math.max(1, math.floor(n * mult))
			profile.Items[key] = (profile.Items[key] or 0) + amount
			given.Items[key] = amount
		end
	end
	return given
end

-- ===== index (Config.Index) =====
-- Marks everything the player owns now as discovered
local function recordIndex(profile)
	local index, now = profile.Index, os.time()
	for _, u in pairs(profile.Units) do
		if Config.Units[u.Name] and not index.Units[u.Name] then index.Units[u.Name] = now end
	end
	for _, a in pairs(profile.Artifacts) do
		local key = Config.ArtifactKey(a.Rarity, a.Stat)
		if not index.Artifacts[key] then index.Artifacts[key] = now end
	end
end

-- ===== quests (Config.Quests) =====
-- The saved state of "Daily" / "Weekly" quests, emptied first when its day / week is over
local function questState(profile, period)
	local saved = profile.Quests[period]
	local now = Config.QuestPeriod(period, os.time())
	if saved.Period ~= now then
		saved.Period, saved.Progress, saved.Claimed = now, {}, {}
	end
	return saved
end

local function addQuestProgress(profile, kind, n)
	if n <= 0 then return end
	for _, period in ipairs(Config.Quests.Order) do
		local progress = questState(profile, period).Progress
		progress[kind] = (progress[kind] or 0) + n
	end
end

local function defaultProfile()
	local units = {}
	for name, copies in pairs(Config.StarterUnits) do
		if Config.Units[name] then
			for _ = 1, copies do newUnit(units, name) end
		end
	end
	return {
		Version = PROFILE_VERSION,
		Settings = { AlwaysHealthBars = false, AutoSkip = Config.AutoSkipDefault, SkipTraitAnim = false },
		Gems = Config.StarterGems,
		Gold = 0,
		Progress = {},
		Units = units,
		Loadout = {}, -- filled by normalizeLoadout / fillLoadout when the profile loads
		Items = {},
		Summon = { Total = 0, Pity = {} },
		Daily = { Streak = 0, LastClaimDay = -1 },
		Artifacts = {},
		Index = { Units = {}, Artifacts = {}, Claimed = {} },
		Quests = {
			Daily = { Period = -1, Progress = {}, Claimed = {} },
			Weekly = { Period = -1, Progress = {}, Claimed = {} },
		},
		TraitRolls = 0,
		Codes = {},
		Purchases = {},
		Flags = { StarterPack = false },
		Stats = { StagesCleared = 0, BossesKilled = 0, Kills = 0, Summons = 0, RobuxSpent = 0, GoldEarned = 0, FirstJoin = os.time() },
	}
end

-- ===== migrations: MIGRATIONS[v] turns a version v profile into version v + 1 =====
local MIGRATIONS = {}

-- v1 -> v2: unit copy counts become unit instances, Materials becomes Items
MIGRATIONS[1] = function(data)
	local oldUnits = typeof(data.Units) == "table" and data.Units or {}
	local units = {}
	for name, copies in pairs(oldUnits) do
		if typeof(name) == "string" and typeof(copies) == "number" then
			for _ = 1, math.max(0, math.floor(copies)) do newUnit(units, name) end
		end
	end
	data.Units = units
	data.Items = typeof(data.Materials) == "table" and data.Materials or {}
	data.Materials = nil
	data.Stats = typeof(data.Stats) == "table" and data.Stats or {}
	data.Stats.FirstJoin = data.Stats.FirstJoin or os.time()
	data.Version = 2
end

local function migrate(data)
	local version = tonumber(data.Version) or 1
	while version < PROFILE_VERSION do
		local step = MIGRATIONS[version]
		if not step then
			error(("PlayerData: no migration from version %d"):format(version))
		end
		step(data)
		version += 1
		data.Version = version
	end
end

-- fills in anything missing from older saves (open-ended tables are left alone)
local function reconcile(data, default)
	for k, v in pairs(default) do
		if data[k] == nil then
			data[k] = deepCopy(v)
		elseif typeof(v) == "table" and typeof(data[k]) == "table" and not OPEN_TABLES[k] then
			reconcile(data[k], v)
		end
	end
end

local function keyFor(player)
	return "Player_" .. player.UserId
end

-- ===== session lock =====
-- Returns true when `lock` belongs to another server that is still alive.
-- In Studio, locks left by earlier Studio play tests are ignored (stopping a test can cut the last save short).
local function lockedByOther(lock)
	if typeof(lock) ~= "table" or lock.JobId == JOB_ID or typeof(lock.Time) ~= "number" then return false end
	if IS_STUDIO and typeof(lock.JobId) == "string" and lock.JobId:sub(1, 7) == "studio-" then return false end
	return os.time() - lock.Time < LOCK_STALE_SECONDS
end

-- ===== saving / loading =====
-- release = true drops the session lock (player leaving / server closing)
function PlayerData.Save(player, release)
	local profile = profiles[player]
	if not profile or loadFailed[player] or not store then return false end
	-- wait for a running save instead of skipping, so the final save on leave is never lost
	local t0 = os.clock()
	while saving[player] and os.clock() - t0 < 30 do task.wait(0.1) end
	if saving[player] then return false end
	saving[player] = true
	local ok, err
	local stolen = false
	for attempt = 1, 3 do
		ok, err = pcall(function()
			store:UpdateAsync(keyFor(player), function(old)
				if typeof(old) == "table" and lockedByOther(old.Lock) then
					stolen = true
					return nil -- another server took the profile over: never overwrite its data
				end
				local out = deepCopy(profile)
				out.Lock = (not release) and { JobId = JOB_ID, Time = os.time() } or nil
				return out
			end)
		end)
		if ok then break end
		warn(("PlayerData: save failed for %s (try %d): %s"):format(player.Name, attempt, tostring(err)))
		task.wait(2 * attempt)
	end
	saving[player] = nil
	if stolen then
		warn(("PlayerData: %s's profile is locked by another server; this server stops saving it"):format(player.Name))
		loadFailed[player] = true
		return false
	end
	if ok then
		dirty[player] = nil
		lastSave[player] = os.clock()
	end
	return ok
end

-- saves soon, without breaking the DataStore write limit (the autosave loop covers the rest)
local function saveSoon(player)
	dirty[player] = true
	if os.clock() - (lastSave[player] or -math.huge) >= MIN_SAVE_GAP then
		task.spawn(PlayerData.Save, player)
	end
end

local function replicate(player)
	local profile = profiles[player]
	if profile and remotes.ProfileUpdated and player.Parent then
		remotes.ProfileUpdated:FireClient(player, deepCopy(profile))
	end
end

-- Reads the profile and takes the session lock in one UpdateAsync.
-- Returns status ("ok" | "locked" | "error"), data (table or nil), err
local function tryAcquire(player)
	if not store then return "nostore", nil end
	local status, result = "ok", nil
	local ok, err = pcall(function()
		store:UpdateAsync(keyFor(player), function(old)
			if typeof(old) == "table" and lockedByOther(old.Lock) then
				status = "locked"
				return nil -- leave it untouched
			end
			status = "ok"
			local data = typeof(old) == "table" and old or defaultProfile()
			data.Lock = { JobId = JOB_ID, Time = os.time() }
			result = data
			return data
		end)
	end)
	if not ok then return "error", nil, err end
	return status, result
end

local function releaseLock(player)
	if not store then return end
	pcall(function()
		store:UpdateAsync(keyFor(player), function(old)
			if typeof(old) ~= "table" or typeof(old.Lock) ~= "table" or old.Lock.JobId ~= JOB_ID then
				return nil
			end
			old.Lock = nil
			return old
		end)
	end)
end

local function loadProfile(player)
	local status, data, err
	local errors, lockedTries = 0, 0
	while true do
		status, data, err = tryAcquire(player)
		if status == "ok" or status == "nostore" then break end
		if player.Parent == nil then return end
		if status == "error" then
			errors += 1
			warn(("PlayerData: load failed for %s (try %d): %s"):format(player.Name, errors, tostring(err)))
			if errors >= 3 then break end
			task.wait(errors)
		else
			lockedTries += 1
			if lockedTries >= LOCK_WAIT_TRIES then break end
			task.wait(LOCK_WAIT_SECONDS) -- the other server is probably still saving: wait for it to let go
		end
	end
	if player.Parent == nil then
		if status == "ok" then releaseLock(player) end
		return
	end

	local profile
	if status ~= "ok" then
		-- play with defaults, but never save over the real data
		warn(("PlayerData: %s plays without saving (%s)"):format(player.Name, status))
		loadFailed[player] = true
		profile = defaultProfile()
	else
		data.Lock = nil
		local migrated, migrateErr = pcall(migrate, data)
		if not migrated then
			warn(("PlayerData: migration failed for %s: %s"):format(player.Name, tostring(migrateErr)))
			loadFailed[player] = true
			releaseLock(player)
			profile = defaultProfile()
		else
			reconcile(data, defaultProfile())
			profile = data
		end
	end
	-- Studio play tests: hand out the test units listed in Config.StudioGrantUnits
	if IS_STUDIO then
		for _, name in ipairs(Config.StudioGrantUnits or {}) do
			if Config.Units[name] and select(2, countUnits(profile.Units, name)) == 0 then
				newUnit(profile.Units, name)
			end
		end
	end
	normalizeLoadout(profile)
	local anyEquipped = false
	for _, uid in ipairs(profile.Loadout) do
		if uid ~= "" then anyEquipped = true end
	end
	if not anyEquipped then fillLoadout(profile) end -- new players / saves from before the loadout existed
	recordIndex(profile) -- saves from before the index existed
	profiles[player] = profile
	replicate(player)
	if not loadFailed[player] then saveSoon(player) end
	for _, callback in ipairs(loadedCallbacks) do
		task.spawn(callback, player, profile)
	end
end

-- ===== public API =====
function PlayerData.Get(player)
	return profiles[player]
end

function PlayerData.WaitForProfile(player, timeout)
	local t0 = os.clock()
	while not profiles[player] and player.Parent and os.clock() - t0 < (timeout or 15) do
		task.wait(0.1)
	end
	return profiles[player]
end

-- callback(player, profile) runs every time a profile finishes loading
function PlayerData.OnProfileLoaded(callback)
	table.insert(loadedCallbacks, callback)
end

-- Returns the unit instance with this id if the player owns it
function PlayerData.GetUnit(player, uid)
	local profile = profiles[player]
	if not profile or typeof(uid) ~= "string" then return nil end
	return profile.Units[uid]
end

-- Is this unit copy in the player's loadout? (only equipped units can be placed)
function PlayerData.IsEquipped(player, uid)
	local profile = profiles[player]
	return profile ~= nil and typeof(uid) == "string" and uid ~= "" and loadoutSlotOf(profile, uid) ~= nil
end

-- Does the player own at least one unit called unitName?
function PlayerData.Owns(player, unitName)
	local profile = profiles[player]
	if not profile then return false end
	local _, n = countUnits(profile.Units, unitName)
	return n > 0
end

local function touch(player)
	dirty[player] = true
	if profiles[player] then recordIndex(profiles[player]) end -- whatever was just gained is discovered
	replicate(player)
end

function PlayerData.AddGold(player, amount)
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" then return false end
	profile.Gold = math.max(0, profile.Gold + math.floor(amount))
	if amount > 0 then profile.Stats.GoldEarned += math.floor(amount) end
	touch(player)
	return true
end

function PlayerData.AddGems(player, amount)
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" then return false end
	profile.Gems = math.max(0, profile.Gems + math.floor(amount))
	touch(player)
	return true
end

function PlayerData.AddItem(player, key, amount)
	local profile = profiles[player]
	if not profile or not Config.Materials[key] or typeof(amount) ~= "number" then return false end
	profile.Items[key] = math.max(0, (profile.Items[key] or 0) + math.floor(amount))
	touch(player)
	return true
end
PlayerData.AddMaterial = PlayerData.AddItem -- old name

-- Adds `copies` new instances of a unit. Returns the list of new instances (nil if storage is full).
function PlayerData.AddUnit(player, unitName, copies)
	local profile = profiles[player]
	if not profile or not Config.Units[unitName] then return nil end
	copies = copies or 1
	local total = countUnits(profile.Units, unitName)
	if total + copies > maxUnits(player) then return nil end
	local added = {}
	for _ = 1, copies do table.insert(added, newUnit(profile.Units, unitName)) end
	touch(player)
	return added
end

function PlayerData.SetSetting(player, key, value)
	local profile = profiles[player]
	if not profile or SETTING_TYPES[key] == nil or typeof(value) ~= SETTING_TYPES[key] then return false end
	profile.Settings[key] = value
	saveSoon(player)
	return true
end

-- Summon on a banner (Config.Banners): count = 1 or 10 pulls. Rolls happen in the Banners module;
-- pity counters live in profile.Summon.Pity[bannerId].
-- Returns true, { Results = { { Unit, UnitId, Rarity, New, Pity } }, Gems, Pity }
-- (plus Unit / UnitId / Rarity / New / Copies of the first result, for single pulls).
function PlayerData.Summon(player, bannerId, count)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	bannerId = bannerId or Config.DefaultBanner
	count = count or 1
	local banner = Config.Banners[bannerId]
	if not banner then return false, "Unknown banner" end
	if count ~= 1 and count ~= 10 then return false, "Bad request" end
	if not Config.BannerActive(bannerId, os.time()) then return false, "This banner has ended" end
	local cost = Config.SummonCost(bannerId, count, player:GetAttribute("Pass_VIP") == true) -- VIP: cheaper
	if profile.Gems < cost then return false, "Not enough gems" end
	if countUnits(profile.Units, "") + count > maxUnits(player) then return false, "Unit storage is full" end

	local counters = profile.Summon.Pity[bannerId] or {}
	profile.Summon.Pity[bannerId] = counters
	profile.Gems -= cost
	local results = {}
	for _ = 1, count do
		local name, rarity, pity = Banners.roll(bannerId, counters)
		local _, before = countUnits(profile.Units, name)
		local unit = newUnit(profile.Units, name)
		if before == 0 and firstEmptySlot(profile) then
			profile.Loadout[firstEmptySlot(profile)] = unit.Id -- first copy of a new unit: equip it right away
		end
		table.insert(results, { Unit = name, UnitId = unit.Id, Rarity = rarity, New = before == 0, Pity = pity, Copies = before + 1 })
	end
	profile.Summon.Total += count
	profile.Stats.Summons += count
	addQuestProgress(profile, "Summons", count)
	touch(player)
	saveSoon(player)
	local first = results[1]
	return true, {
		Results = results,
		Gems = profile.Gems,
		Pity = deepCopy(counters),
		Unit = first.Unit, UnitId = first.UnitId, Rarity = first.Rarity, New = first.New, Copies = first.Copies,
	}
end

-- Has the player cleared this stage at least once?
function PlayerData.HasCleared(player, stageId)
	local profile = profiles[player]
	return profile ~= nil and profile.Progress[stageId] == true
end

-- Rewards for a finished stage. result = { Won, Round, Kills, BossKilled, Surrender, StageId }
-- Gems and materials are multiplied by the stage's difficulty (Config.Difficulties[d].Rewards) and
-- its own Rewards multiplier.
-- Returns { Gems = n, Materials = { key = n }, UnitXP = n, LevelUps = { { Name, Level } } }
-- (also saved to the profile). Every equipped unit gets UnitXP.
function PlayerData.GrantStageRewards(player, result)
	local profile = profiles[player]
	local rewards = { Gems = 0, Materials = {} }
	if not profile or result.Surrender then return rewards end
	local R = Config.Rewards
	local stage = Config.Stages[result.StageId or ""]
	local difficulty = stage and Config.Difficulties[stage.Difficulty]
	local mult = (difficulty and difficulty.Rewards or 1) * (stage and stage.Rewards or 1)
	rewards.Gems = math.floor(((result.Won and R.VictoryGems or R.DefeatGems) + result.Round * R.GemsPerRound) * mult)
	local essence = math.floor(((result.Won and R.EssenceBase or 0) + math.floor(result.Kills / R.KillsPerEssence)) * mult)
	if essence > 0 then rewards.Materials.WispEssence = essence end
	if result.BossKilled then rewards.Materials.VoidCrystal = R.BossCrystals end
	-- x2 Drop Rate gamepass: stage materials are doubled
	if player:GetAttribute("Pass_DropRate2") then
		for key, n in pairs(rewards.Materials) do rewards.Materials[key] = n * Config.Monetization.DropRateMult end
	end
	-- Guaranteed Trait (#26): a very rare drop for clearing the hardest stages
	local rare = Config.GuaranteedTraitDrop
	if result.Won and stage and rare.Difficulties[stage.Difficulty] and rng:NextNumber() < rare.Chance then
		rewards.Materials.GuaranteedTrait = 1
	end

	profile.Gems += rewards.Gems
	for key, n in pairs(rewards.Materials) do
		profile.Items[key] = (profile.Items[key] or 0) + n
	end
	profile.Stats.Kills += result.Kills
	if result.Won then
		profile.Stats.StagesCleared += 1
		if stage then profile.Progress[result.StageId] = true end
	end
	rewards.StageId = result.StageId
	if result.BossKilled then profile.Stats.BossesKilled += 1 end
	addQuestProgress(profile, "Kills", result.Kills)
	addQuestProgress(profile, "Clears", result.Won and 1 or 0)
	addQuestProgress(profile, "Bosses", result.BossKilled and 1 or 0)

	-- artifacts: a chance for the boss kill and one for the clear (Config.Artifacts.Drops)
	rewards.Artifacts = {}
	local drops = Config.Artifacts.Drops
	for _, chance in ipairs({ result.BossKilled and drops.Boss or 0, result.Won and drops.Clear or 0 }) do
		if chance > 0 and math.random() < chance then
			local artifact = newArtifact(profile)
			if artifact then table.insert(rewards.Artifacts, artifact) end
		end
	end

	-- unit drops (#25): a stage can drop units for clearing it: Config.Stages[id].UnitDrops = { Name = chance }
	rewards.Units = {}
	if result.Won and stage and stage.UnitDrops then
		for name, chance in pairs(stage.UnitDrops) do
			if Config.Units[name] and rng:NextNumber() < chance and countUnits(profile.Units, "") < maxUnits(player) then
				newUnit(profile.Units, name)
				table.insert(rewards.Units, name)
			end
		end
	end

	local L = Config.Leveling
	local xp = (L.XpBase + L.XpPerRound * result.Round) * (result.Won and L.VictoryMult or 1)
	rewards.UnitXP = xp
	rewards.LevelUps = {}
	for _, uid in ipairs(profile.Loadout) do
		local unit = profile.Units[uid]
		if unit and addXp(unit, xp) > 0 then
			table.insert(rewards.LevelUps, { Name = unit.Name, Level = unit.Level })
		end
	end
	touch(player)
	saveSoon(player)
	return rewards
end

-- ===== inventory actions (only outside a stage) =====
local function busy()
	return workspace:GetAttribute("State") == "Playing"
end

-- Puts unit `uid` into loadout `slot` (moving it if it is already in another slot).
-- uid = "" empties the slot. slot = nil uses the first empty slot.
function PlayerData.Equip(player, uid, slot)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	if busy() then return false, "You can't change your loadout during a stage" end
	if typeof(uid) ~= "string" then return false, "Bad request" end
	if slot ~= nil and (typeof(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Config.LoadoutSlots) then
		return false, "Bad slot"
	end
	if uid == "" then
		if not slot then return false, "Bad slot" end
		profile.Loadout[slot] = ""
	else
		local unit = profile.Units[uid]
		if not unit then return false, "You do not own this unit" end
		local current = loadoutSlotOf(profile, uid)
		-- only one copy of each unit type: a second copy replaces the first one in its slot
		local sameType = slotOfType(profile, unit.Name, uid)
		if sameType then slot = sameType end
		slot = slot or current or firstEmptySlot(profile)
		if not slot then return false, "Your loadout is full: pick a slot" end
		if current then profile.Loadout[current] = "" end
		profile.Loadout[slot] = uid
	end
	touch(player)
	saveSoon(player)
	return true
end

function PlayerData.SetLocked(player, uid, locked)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	local unit = typeof(uid) == "string" and profile.Units[uid]
	if not unit or typeof(locked) ~= "boolean" then return false, "Bad request" end
	unit.Locked = locked
	touch(player)
	saveSoon(player)
	return true
end

-- Sells unit copies for Gold (Config.Rarities[r].SellGold). Locked and equipped units are skipped.
-- Returns true, gold earned, units sold.
function PlayerData.SellUnits(player, uids)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	if busy() then return false, "You can't sell units during a stage" end
	if typeof(uids) ~= "table" or #uids == 0 or #uids > maxUnits(player) then return false, "Bad request" end
	local owned = countUnits(profile.Units, "")
	local gold, sold = 0, 0
	for _, uid in ipairs(uids) do
		local unit = typeof(uid) == "string" and profile.Units[uid]
		-- Unobtainable units (developer only, given again on every join) are never sold for Gold
		local def = unit and Config.Units[unit.Name]
		if unit and not unit.Locked and not loadoutSlotOf(profile, uid) and owned - sold > 1
			and not (def and def.Unobtainable) then
			profile.Units[uid] = nil
			gold += Config.RarityOf(unit.Name).SellGold
			sold += 1
		end
	end
	if sold == 0 then return false, "Nothing to sell (locked, equipped, or your last unit)" end
	profile.Gold += gold
	profile.Stats.GoldEarned += gold
	touch(player)
	saveSoon(player)
	return true, gold, sold
end

-- Feeds up to `amount` Wisp Essence to a unit (never more than it needs to reach its level cap).
-- Returns true, essence used, levels gained.
function PlayerData.FeedUnit(player, uid, amount)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	if busy() then return false, "You can't level units during a stage" end
	local unit = typeof(uid) == "string" and profile.Units[uid]
	if not unit or typeof(amount) ~= "number" or amount < 1 then return false, "Bad request" end
	local have = profile.Items.WispEssence or 0
	if have <= 0 then return false, "No Wisp Essence" end
	local need = math.ceil(xpToCap(unit) / Config.Leveling.XpPerEssence)
	if need <= 0 then return false, "Already max level" end
	local use = math.min(math.floor(amount), have, need)
	profile.Items.WispEssence = have - use
	local gained = addXp(unit, use * Config.Leveling.XpPerEssence)
	touch(player)
	saveSoon(player)
	return true, use, gained
end

-- ===== Trait rolling (#20): a new trait for a unit copy =====
-- Uses 1 Trait Stone; the new trait is rolled by weight (Config.Traits) and replaces the old one.
-- guaranteed = true uses 1 Guaranteed Trait instead (#26): only traits of Config.GuaranteedTraitMinTier
-- or better can come out. confirmLocked must be true to roll a locked unit.
-- Returns true, { OldTrait, NewTrait, Guaranteed }
function PlayerData.RollTrait(player, uid, confirmLocked, guaranteed)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	if busy() then return false, "You can't roll traits during a stage" end
	local unit = typeof(uid) == "string" and profile.Units[uid]
	if not unit then return false, "You do not own this unit" end
	if unit.Locked and confirmLocked ~= true then return false, "This unit is locked" end
	local item = guaranteed == true and "GuaranteedTrait" or "TraitStone"
	if (profile.Items[item] or 0) < 1 then return false, "No " .. Config.Materials[item].Name end
	profile.Items[item] -= 1
	local old = unit.Trait
	unit.Trait = weightedPick(Config.TraitOrder, function(key) return Config.Traits[key].Weight end,
		guaranteed == true and function(key) return Config.Traits[key].Tier >= Config.GuaranteedTraitMinTier end or nil)
	profile.TraitRolls = (profile.TraitRolls or 0) + 1
	touch(player)
	saveSoon(player)
	return true, { OldTrait = old, NewTrait = unit.Trait, Guaranteed = guaranteed == true }
end

-- ===== Artifacts (#21) =====
-- Puts artifact `artifactId` on unit `uid` (taking it off whoever wore it). uid = "" takes it off.
function PlayerData.EquipArtifact(player, artifactId, uid)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	if busy() then return false, "You can't change artifacts during a stage" end
	if typeof(artifactId) ~= "string" or not profile.Artifacts[artifactId] or typeof(uid) ~= "string" then
		return false, "Bad request"
	end
	local wearer = wearerOf(profile, artifactId)
	if wearer then wearer.Artifact = nil end
	if uid ~= "" then
		local unit = profile.Units[uid]
		if not unit then return false, "You do not own this unit" end
		unit.Artifact = artifactId -- replaces the one it wore (that one goes back to the bag)
	end
	touch(player)
	saveSoon(player)
	return true
end

-- Breaks an artifact for Gold (Config.Artifacts.Rarities[r].ScrapGold). Worn artifacts can't be scrapped.
function PlayerData.ScrapArtifact(player, artifactId)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	if busy() then return false, "You can't scrap artifacts during a stage" end
	local artifact = typeof(artifactId) == "string" and profile.Artifacts[artifactId]
	if not artifact then return false, "Bad request" end
	if wearerOf(profile, artifactId) then return false, "Take it off the unit first" end
	profile.Artifacts[artifactId] = nil
	local gold = Config.Artifacts.Rarities[artifact.Rarity].ScrapGold
	profile.Gold += gold
	profile.Stats.GoldEarned += gold
	touch(player)
	saveSoon(player)
	return true, gold
end

-- ===== Daily rewards (#29) =====
-- The UTC day number (server clock only)
local function today()
	return os.time() // 86400
end

-- Which day of the cycle the next claim would be, and whether it can be claimed now
local function nextDaily(profile)
	local d = profile.Daily
	local claimable = d.LastClaimDay < today()
	-- a missed day pauses the streak: the next claim is simply the next day of the cycle
	local day = claimable and (d.Streak % #Config.Daily.Rewards) + 1 or d.Streak
	return day, claimable
end

-- Returns true, { Day, Rewards = { Gems, Items } }
function PlayerData.ClaimDaily(player)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	local day, claimable = nextDaily(profile)
	if not claimable then return false, "Already claimed today" end
	local given = grantBundle(profile, Config.Daily.Rewards[day])
	profile.Daily.Streak = day
	profile.Daily.LastClaimDay = today()
	touch(player)
	saveSoon(player)
	return true, { Day = day, Rewards = given }
end

-- ===== Index and quest rewards =====
-- Claims every index reward that is ready. Returns true, { Rewards = { Gems, Items }, Count }
function PlayerData.ClaimIndex(player)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	local total = { Gems = 0, Items = {} }
	local list = Config.IndexClaimable(profile.Index)
	if #list == 0 then return false, "Nothing to claim yet" end
	for _, entry in ipairs(list) do
		profile.Index.Claimed[entry.Id] = true
		local given = grantBundle(profile, entry.Reward)
		total.Gems += given.Gems
		for key, n in pairs(given.Items) do total.Items[key] = (total.Items[key] or 0) + n end
	end
	touch(player)
	saveSoon(player)
	return true, { Rewards = total, Count = #list }
end

-- Claims quest `questId` of "Daily" / "Weekly". Returns true, { Rewards = { Gems, Items } }
function PlayerData.ClaimQuest(player, period, questId)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	if typeof(period) ~= "string" or not table.find(Config.Quests.Order, period) then return false, "Bad request" end
	for _, quest in ipairs(Config.Quests[period]) do
		if quest.Id == questId then
			local saved = questState(profile, period)
			local _, done, claimed = Config.QuestStatus(profile.Quests, period, quest, os.time())
			if claimed then return false, "Already claimed" end
			if not done then return false, "This quest isn't complete yet" end
			saved.Claimed[questId] = true
			local given = grantBundle(profile, quest.Reward)
			touch(player)
			saveSoon(player)
			return true, { Rewards = given }
		end
	end
	return false, "Bad request"
end

-- For the Studio debug command only
function PlayerData.AddQuestProgress(player, kind, n)
	local profile = profiles[player]
	if not profile then return false end
	addQuestProgress(profile, kind, n)
	touch(player)
	return true
end

-- ===== Robux purchases (#22) =====
-- Grants developer product `key` for receipt `purchaseId` exactly once, and only says yes after the
-- profile has been saved. Returns true when the purchase is (or already was) granted.
function PlayerData.GrantPurchase(player, purchaseId, key, robux)
	local profile = profiles[player]
	local product = Config.Monetization.Products[key]
	if not profile or loadFailed[player] or not product then return false end
	if profile.Purchases[purchaseId] then return true end -- already granted (Roblox retried the receipt)
	if product.OneTime and profile.Flags[key] then
		-- bought twice somehow: record it so the receipt stops coming back, give nothing more
		profile.Purchases[purchaseId] = os.time()
		return PlayerData.Save(player)
	end
	local before = { Gems = profile.Gems, Items = deepCopy(profile.Items), Flags = deepCopy(profile.Flags), Robux = profile.Stats.RobuxSpent }
	grantBundle(profile, product)
	-- Unit = a rarity: one random obtainable, non-limited unit of it (kept even when storage is full)
	local bonusUnit = nil
	if product.Unit then
		local pool = {}
		for name, def in pairs(Config.Units) do
			if def.Rarity == product.Unit and not def.Unobtainable and not def.Limited then table.insert(pool, name) end
		end
		table.sort(pool)
		if #pool > 0 then bonusUnit = newUnit(profile.Units, pool[rng:NextInteger(1, #pool)]) end
	end
	if product.OneTime then profile.Flags[key] = true end
	profile.Purchases[purchaseId] = os.time()
	profile.Stats.RobuxSpent += typeof(robux) == "number" and robux or 0
	if PlayerData.Save(player) then
		touch(player)
		return true
	end
	-- not saved: undo, so the retried receipt grants it again later
	profile.Gems, profile.Items, profile.Flags, profile.Stats.RobuxSpent = before.Gems, before.Items, before.Flags, before.Robux
	if bonusUnit then profile.Units[bonusUnit.Id] = nil end
	profile.Purchases[purchaseId] = nil
	replicate(player)
	return false
end

-- ===== Codes (#28) =====
-- Redeems a code from the Codes module (server only; the list is never sent to clients).
-- Case-insensitive, trimmed, once per account. Returns true, { Code, Rewards = { Gems, Items } }
function PlayerData.RedeemCode(player, text)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	if typeof(text) ~= "string" or #text > 40 then return false, "Invalid code" end
	local code = string.upper((text:gsub("^%s+", ""):gsub("%s+$", "")))
	local entry = Codes.List[code]
	if code == "" or not entry then return false, "Invalid code" end
	if entry.Expires and os.time() >= entry.Expires then return false, "This code has expired" end
	if profile.Codes[code] then return false, "You already used this code" end
	if entry.MinStages and profile.Stats.StagesCleared < entry.MinStages then
		return false, ("Clear %d stage%s first"):format(entry.MinStages, entry.MinStages == 1 and "" or "s")
	end
	local given = grantBundle(profile, entry.Rewards or {})
	profile.Codes[code] = os.time()
	touch(player)
	saveSoon(player)
	return true, { Code = code, Rewards = given }
end

-- ===== Gold shop (#50) =====
-- Buys Config.GoldShop[key] with Gold. Returns true, { Key, Rewards = { Gems, Items } }
function PlayerData.BuyWithGold(player, key)
	local profile = profiles[player]
	if not profile then return false, "Your data is still loading" end
	local offer = typeof(key) == "string" and Config.GoldShop[key]
	if not offer then return false, "Bad request" end
	if profile.Gold < offer.Gold then return false, "Not enough Gold" end
	profile.Gold -= offer.Gold
	local given = grantBundle(profile, offer)
	touch(player)
	saveSoon(player)
	return true, { Key = key, Rewards = given }
end

-- ===== setup =====
function PlayerData.init(remotesFolder)
	local function newRemote(className, name)
		local r = Instance.new(className)
		r.Name = name
		r.Parent = remotesFolder
		remotes[name] = r
		return r
	end
	newRemote("RemoteEvent", "ProfileUpdated")
	newRemote("RemoteEvent", "StageRewards")
	local getProfile = newRemote("RemoteFunction", "GetProfile")
	local setSetting = newRemote("RemoteEvent", "SetSetting")
	local summon = newRemote("RemoteFunction", "Summon")
	local equipUnit = newRemote("RemoteFunction", "EquipUnit")
	local lockUnit = newRemote("RemoteFunction", "LockUnit")
	local sellUnits = newRemote("RemoteFunction", "SellUnits")
	local feedUnit = newRemote("RemoteFunction", "FeedUnit")
	local rollTrait = newRemote("RemoteFunction", "RollTrait")
	local equipArtifact = newRemote("RemoteFunction", "EquipArtifact")
	local scrapArtifact = newRemote("RemoteFunction", "ScrapArtifact")
	local claimDaily = newRemote("RemoteFunction", "ClaimDaily")
	local claimIndex = newRemote("RemoteFunction", "ClaimIndex")
	local claimQuest = newRemote("RemoteFunction", "ClaimQuest")
	local redeemCode = newRemote("RemoteFunction", "RedeemCode")
	local buyWithGold = newRemote("RemoteFunction", "BuyWithGold")

	equipUnit.OnServerInvoke = function(player, uid, slot)
		if not RateLimit.allow(player, "EquipUnit", 5) then return false, "Please wait" end
		return PlayerData.Equip(player, uid, slot)
	end
	lockUnit.OnServerInvoke = function(player, uid, locked)
		if not RateLimit.allow(player, "LockUnit", 5) then return false, "Please wait" end
		return PlayerData.SetLocked(player, uid, locked)
	end
	sellUnits.OnServerInvoke = function(player, uids)
		if not RateLimit.allow(player, "SellUnits", 3) then return false, "Please wait" end
		return PlayerData.SellUnits(player, uids)
	end
	feedUnit.OnServerInvoke = function(player, uid, amount)
		if not RateLimit.allow(player, "FeedUnit", 5) then return false, "Please wait" end
		return PlayerData.FeedUnit(player, uid, amount)
	end
	rollTrait.OnServerInvoke = function(player, uid, confirmLocked, guaranteed)
		if not RateLimit.allow(player, "RollTrait", 3) then return false, "Please wait" end
		return PlayerData.RollTrait(player, uid, confirmLocked, guaranteed)
	end
	-- codes: at most Codes.PerMinute tries a minute per player (guessing codes gets nowhere)
	local codeTries = {} -- [player] = { os.clock() of each recent try }
	redeemCode.OnServerInvoke = function(player, text)
		local tries = codeTries[player] or {}
		codeTries[player] = tries
		local now = os.clock()
		while tries[1] and now - tries[1] >= 60 do table.remove(tries, 1) end
		if #tries >= Codes.PerMinute then return false, "Too many tries, wait a minute" end
		table.insert(tries, now)
		return PlayerData.RedeemCode(player, text)
	end
	Players.PlayerRemoving:Connect(function(player) codeTries[player] = nil end)
	buyWithGold.OnServerInvoke = function(player, key)
		if not RateLimit.allow(player, "BuyWithGold", 5) then return false, "Please wait" end
		return PlayerData.BuyWithGold(player, key)
	end
	equipArtifact.OnServerInvoke = function(player, artifactId, uid)
		if not RateLimit.allow(player, "EquipArtifact", 5) then return false, "Please wait" end
		return PlayerData.EquipArtifact(player, artifactId, uid)
	end
	scrapArtifact.OnServerInvoke = function(player, artifactId)
		if not RateLimit.allow(player, "ScrapArtifact", 5) then return false, "Please wait" end
		return PlayerData.ScrapArtifact(player, artifactId)
	end
	claimDaily.OnServerInvoke = function(player)
		if not RateLimit.allow(player, "ClaimDaily", 2) then return false, "Please wait" end
		return PlayerData.ClaimDaily(player)
	end
	claimIndex.OnServerInvoke = function(player)
		if not RateLimit.allow(player, "ClaimIndex", 2) then return false, "Please wait" end
		return PlayerData.ClaimIndex(player)
	end
	claimQuest.OnServerInvoke = function(player, period, questId)
		if not RateLimit.allow(player, "ClaimQuest", 5) then return false, "Please wait" end
		return PlayerData.ClaimQuest(player, period, questId)
	end

	getProfile.OnServerInvoke = function(player)
		if not RateLimit.allow(player, "GetProfile", 2) then return nil end
		local profile = PlayerData.WaitForProfile(player, 60)
		return profile and deepCopy(profile) or nil
	end
	setSetting.OnServerEvent:Connect(function(player, key, value)
		if not RateLimit.allow(player, "SetSetting", 5) then return end
		if typeof(key) == "string" then PlayerData.SetSetting(player, key, value) end
	end)
	local summoning = {}
	summon.OnServerInvoke = function(player, bannerId, count)
		if summoning[player] or not RateLimit.allow(player, "Summon", 3) then return false, "Please wait" end
		summoning[player] = true
		if bannerId ~= nil and typeof(bannerId) ~= "string" then bannerId = nil end
		if count ~= nil and typeof(count) ~= "number" then count = nil end
		local ok, result = PlayerData.Summon(player, bannerId, count)
		task.delay(0.4, function() summoning[player] = nil end)
		return ok, result
	end

	Players.PlayerAdded:Connect(function(player) task.spawn(loadProfile, player) end)
	for _, player in ipairs(Players:GetPlayers()) do task.spawn(loadProfile, player) end

	Players.PlayerRemoving:Connect(function(player)
		if profiles[player] then PlayerData.Save(player, true) end
		profiles[player], loadFailed[player], dirty[player], lastSave[player], saving[player] = nil, nil, nil, nil, nil
	end)

	-- autosave: every loaded profile is written, even when nothing changed, so its lock stays fresh
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in pairs(profiles) do
				if player.Parent and not loadFailed[player] then task.spawn(PlayerData.Save, player) end
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for _, player in ipairs(Players:GetPlayers()) do
			if profiles[player] then
				pending += 1
				task.spawn(function()
					PlayerData.Save(player, true)
					pending -= 1
				end)
			end
		end
		local t0 = os.clock()
		while pending > 0 and os.clock() - t0 < 25 do task.wait(0.1) end
	end)
end

return PlayerData
