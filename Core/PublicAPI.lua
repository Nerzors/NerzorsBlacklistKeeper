-- Nerzors Blacklist Keeper - public API (LibNBKApi-1.0)
--
-- What OTHER ADDONS (Plater scripts, WeakAuras, your own interface) may use to read
-- NBK's lists and to hear about changes. Everything here is a stable contract: names
-- and arguments only change with LibNBKApi-2.0. NBK's own tables are not.
--
-- ─── Getting it ─────────────────────────────────────────────────────────
--
--   local NBKApi = LibStub and LibStub("LibNBKApi-1.0", true)
--   if NBKApi then
--       if NBKApi:IsUnitBlacklisted("mouseover") then ... end
--       if NBKApi:IsBlacklisted("Jaina", "Stormrage") then ... end
--   end
--
--   Always check for nil: the user may not have NBK. It is there as soon as NBK's
--   files are loaded; until NBK's saved data is (ADDON_LOADED), the lists are empty.
--
-- ─── Versions ───────────────────────────────────────────────────────────
--
--   NBKApi.VERSION -> number. New functions and events raise it, nothing existing
--   changes.
--     1  name queries, iterators, events
--     2  unit queries (Is/GetUnit...), FromUnitName, names from a unit on WoW: Forever
--
-- ─── Reading ────────────────────────────────────────────────────────────
--
--   Upper and lower case, spaces around a name and spaces in a realm do not matter.
--   Without a realm it is the player's own. "Name-Realm" works as one text.
--
--   A unit that does not exist, is no player, or whose name the game keeps secret
--   (Retail instances) gives false / nil, never an error. So does a secret name.
--
--   Every entry is a copy: changing it does not change NBK's data.
--
--   Blacklist:
--     NBKApi:IsBlacklisted(name, realm)      -> boolean
--     NBKApi:IsMuted(name, realm)            -> boolean     on the list and muted
--     NBKApi:GetBlacklistEntry(name, realm)  -> entry | nil
--     NBKApi:IsUnitBlacklisted(unit)         -> boolean
--     NBKApi:IsUnitMuted(unit)               -> boolean
--     NBKApi:GetUnitBlacklistEntry(unit)     -> entry | nil
--     NBKApi:CountBlacklist()                -> number
--     NBKApi:IterateBlacklist()              -> iterator of key, entry
--
--   Remembered players (without that module: false, nil, nothing):
--     NBKApi:IsRemembered(name, realm)       -> boolean
--     NBKApi:GetRememberEntry(name, realm)   -> entry | nil
--     NBKApi:IsUnitRemembered(unit)          -> boolean
--     NBKApi:GetUnitRememberEntry(unit)      -> entry | nil
--     NBKApi:IterateRemembered()             -> iterator of key, entry
--
--   Recent groups (the same):
--     NBKApi:IsRecent(name, realm)           -> boolean
--     NBKApi:GetRecents()                    -> array of entries, newest first
--
--   Names:
--     NBKApi:FromUnitName(name, realm)       -> name, realm
--
--   A blacklist entry:
--     { name, realm, class, classColor, addedAt, zone, reason, notes, mute, shareable,
--       addedBy, lastSeen, encounterCount, pinned }
--     classColor is "rrggbb". A reason NBK brings along is its English text.
--
-- ─── WoW: Forever ───────────────────────────────────────────────────────
--
--   Characters have a first and a second name there and no realm: NBK keeps
--   name = "Freyja Runa", realm = "". UnitName answers ("Freyja", "Runa"), the second
--   name where other clients put the realm. The unit queries know, and the name queries
--   take ("Freyja", "Runa"), "Freyja-Runa", "Freyja Runa" and any of them with a server
--   ID. A "realm" without digits is a second name there; server IDs have digits.
--
--     NBKApi:FromUnitName("Freyja", "Runa")     -> "Freyja Runa", nil
--     NBKApi:FromUnitName("Freyja-Runa")        -> "Freyja Runa", nil
--     NBKApi:FromUnitName("Jaina", "Stormrage") -> "Jaina", "Stormrage"
--
-- ─── Events (CallbackHandler-1.0) ───────────────────────────────────────
--
--   NBKApi.RegisterCallback(owner, event, handler[, arg])
--   NBKApi.UnregisterCallback(owner, event)
--   NBKApi.UnregisterAllCallbacks(owner)
--
--   owner: a table or text of yours (NBKApi:RegisterCallback works, but all who do that
--   share one place per event). handler: a function, or the name of a method of
--   owner. The event's name comes first.
--
--     "BLACKLIST_ENTRY_ADDED"    event, name, realm, entry
--     "BLACKLIST_ENTRY_REMOVED"  event, name, realm
--     "BLACKLIST_ENTRY_CHANGED"  event, name, realm, entry
--     "BLACKLIST_CHANGED"        event
--         After any of the three, once for everything that happened together, and alone
--         after an import, a sync or a clear. Enough to "read it all again". Meeting a
--         player again (lastSeen, encounterCount) is no change.
--
--   Example:
--     NBKApi.RegisterCallback("MyAddon", "BLACKLIST_ENTRY_ADDED", function(_, name, realm, entry)
--         print(name, "blacklisted:", entry.reason)
--     end)

local _, V3 = ...
local Names, Classes, Blacklist = V3.Names, V3.Classes, V3.Blacklist

local MAJOR, MINOR = "LibNBKApi-1.0", 2
local Api = LibStub:NewLibrary(MAJOR, MINOR)
if not Api then return end
Api.VERSION = MINOR

local callbacks = LibStub("CallbackHandler-1.0"):New(Api)

-- ─── Copies ─────────────────────────────────────────────────────────────

local function copy(entry)
    if not entry then return nil end
    local c = {}
    for k, v in pairs(entry) do c[k] = v end
    if entry.class then c.classColor = Classes.Hex(entry.class) end
    return c
end

local function copies(list)
    local key, entry
    return function()
        key, entry = next(list, key)
        if key ~= nil then return key, copy(entry) end
    end
end

-- ─── Who ────────────────────────────────────────────────────────────────

local function keyOf(name, realm) return (Names.Key(Names.FromUnitName(name, realm))) end
local function keyOfUnit(unit)
    if type(unit) ~= "string" then return nil end
    return (Names.UnitKey(unit))
end

function Api:FromUnitName(name, realm) return Names.FromUnitName(name, realm) end

-- ─── Blacklist ──────────────────────────────────────────────────────────

local function listed(key) return Blacklist.Find(key) end
local function muted(key)
    local entry = listed(key)
    return entry ~= nil and entry.mute ~= false
end

function Api:IsBlacklisted(name, realm) return listed(keyOf(name, realm)) ~= nil end
function Api:IsMuted(name, realm) return muted(keyOf(name, realm)) end
function Api:GetBlacklistEntry(name, realm) return copy(listed(keyOf(name, realm))) end
function Api:IsUnitBlacklisted(unit) return listed(keyOfUnit(unit)) ~= nil end
function Api:IsUnitMuted(unit) return muted(keyOfUnit(unit)) end
function Api:GetUnitBlacklistEntry(unit) return copy(listed(keyOfUnit(unit))) end
function Api:CountBlacklist() return Blacklist.Count() end
function Api:IterateBlacklist() return copies(Blacklist.All()) end

-- ─── Remembered players, recent groups ──────────────────────────────────
-- The services come with their modules (phase 6): All() is key -> entry for the first,
-- an array for the second; Find(key).

local NONE = {}
local function remembered(key) return key and V3.Remember and V3.Remember.Find(key) or nil end

function Api:IsRemembered(name, realm) return remembered(keyOf(name, realm)) ~= nil end
function Api:GetRememberEntry(name, realm) return copy(remembered(keyOf(name, realm))) end
function Api:IsUnitRemembered(unit) return remembered(keyOfUnit(unit)) ~= nil end
function Api:GetUnitRememberEntry(unit) return copy(remembered(keyOfUnit(unit))) end
function Api:IterateRemembered() return copies(V3.Remember and V3.Remember.All() or NONE) end

function Api:IsRecent(name, realm)
    local key = keyOf(name, realm)
    return key ~= nil and V3.Recents ~= nil and V3.Recents.Find(key) ~= nil
end
function Api:GetRecents()
    local out = {}
    for i, entry in ipairs(V3.Recents and V3.Recents.All() or NONE) do out[i] = copy(entry) end
    return out
end

-- ─── Events ─────────────────────────────────────────────────────────────

-- Many at once: only BLACKLIST_CHANGED
local BULK = { import = true, sync = true, clear = true }
local SEEN = { lastSeen = true, encounterCount = true }
local changed = false

V3.On("BLACKLIST_ADDED", function(_, entry, why)
    changed = true
    if not BULK[why] then callbacks:Fire("BLACKLIST_ENTRY_ADDED", entry.name, entry.realm, copy(entry)) end
end)

V3.On("BLACKLIST_REMOVED", function(_, entry, info)
    changed = true
    if not BULK[info.why] then callbacks:Fire("BLACKLIST_ENTRY_REMOVED", entry.name, entry.realm) end
end)

V3.On("BLACKLIST_UPDATED", function(_, entry, fields)
    local real = false
    for _, field in ipairs(fields) do real = real or not SEEN[field] end
    if not real then return end
    changed = true
    -- "*": a whole record in place of another, by an import or a sync
    if fields[1] ~= "*" then callbacks:Fire("BLACKLIST_ENTRY_CHANGED", entry.name, entry.realm, copy(entry)) end
end)

V3.On("BLACKLIST_CHANGED", function()
    if not changed then return end
    changed = false
    callbacks:Fire("BLACKLIST_CHANGED")
end)
