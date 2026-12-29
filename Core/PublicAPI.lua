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
--     3  a page in NBK's settings, players onto the blacklist, GetLanguage (NBK 3.1)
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
--     NBKApi:GetPlayerKey(name, realm)       -> key, name, realm | nil      (VERSION 3)
--         The same key means the same player, however the name is written; the iterators
--         give it, too. Compare it, don't take it apart or save it. nil: no name.
--
--   A blacklist entry:
--     { name, realm, class, classColor, addedAt, zone, reason, notes, mute, shareable,
--       addedBy, lastSeen, encounterCount, pinned, source }
--     classColor is "rrggbb". source: the title of the addon that added it, or nil. A reason NBK brings along is its English text.
--
-- ─── Language ───────────────────────────────────────────────────────────
--
--   NBKApi:GetLanguage() -> "enUS", "deDE", "frFR", ...                     (VERSION 3)
--       The language NBK speaks: the user can choose another one than the game's. Texts of
--       yours inside NBK (settings page) fit when they follow it, not GetLocale(). It is
--       right once NBK's saved data is there - with NBK in your OptionalDeps from your
--       first line on - and changes only with a reload. 3.1.0-beta.1 does not have it yet:
--       ask for the function, not only for the VERSION.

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
--         after an import, a sync, a clear or many from an addon. Enough to "read it all again". Meeting a
--         player again (lastSeen, encounterCount) is no change.
--
--   Example:
--     NBKApi.RegisterCallback("MyAddon", "BLACKLIST_ENTRY_ADDED", function(_, name, realm, entry)
--         print(name, "blacklisted:", entry.reason)
--     end)
--
-- ─── A page of yours in NBK's settings (VERSION 3) ──────────────────────
--
--   NBKApi:RegisterSettingsPage(addon, page)   -> true | nil, reason
--
--   addon   the name of your folder: local addon = ...
--   page    { title, text, icon, groups = { { title, options = { option, ... } }, ... } }
--           text and icon (path or file ID) may be missing
--
--   You describe the options, NBK draws them; one page per addon, once. The reason
--   names the field: "groups[1].options[2].min: number expected, got nil". Fields NBK
--   does not know are ignored. For lists and larger things open a window of your own.
--
--   Every option: type, title, text (may be missing), enabled() -> false: dimmed
--     "switch"   get() -> boolean, set(on)
--     "select"   get() -> value, set(value), choices = { { value, text }, ... } or a
--                function that returns such a list
--     "range"    get() -> number, set(number), min, max, step, format(number) -> text
--     "button"   label, run()
--     "note"     only text, here also a function; title may be missing
--   With default (not for button and note) "Reset page" works and changes are marked.
--
--   NBK stores nothing of it: get() and set() are asked, at every draw. All texts come
--   from you, in the user's language. Errors in your functions are shown by the game;
--   the option then says "Error in this module".
--
--   NBK puts the page under "External modules" and says above it that it is not NBK's,
--   with Author and Version of your TOC.
--
--   NBKApi:RefreshSettingsPage(addon)   -> true | nil, reason
--       Your values changed somewhere else: NBK draws them again. After set() and run()
--       it does so by itself.
--   NBKApi:OpenSettingsPage(addon)      -> true | nil, reason
--       reason: "no page", or "not ready" before NBK's saved data is there
--
-- ─── Players onto the blacklist (VERSION 3) ─────────────────────────────
--
--   NBKApi:AddToBlacklist(addon, players, done)   -> true | nil, reason
--
--   addon    the name of your folder
--   players  a list, also for one: { { name, realm, reason, notes, class, mute, addedAt }, ... }
--            name = "Jaina", realm = "Stormrage" (or "Jaina-Stormrage"; no realm: the
--            player's own), class = "MAGE"; only the name is needed.
--            mute = true or false (without it the user's setting for new entries counts)
--            and addedAt (as time() gives it; not in the future) are for lists from elsewhere
--   done     function(result), may be missing. Called exactly once, unless the game ends
--            or reloads before the user answered:
--              result.status    "done"
--                               "denied"      the user does not want that
--                               "unanswered"  the question was closed; it comes again
--                                             after the next login
--              result.added, result.listed, result.invalid    how many; listed: on the
--                               blacklist or remembered already, they stay as they are
--
--   The first time NBK asks the user whether your addon may do that, never in combat;
--   your players wait. The user can change it on your page in NBK's settings.
--   nil, reason: a mistake in the call ("players[2].reason: string expected, got number"),
--   or "not ready" before NBK's saved data is there. Then done is not called.
--
--   You only add. New entries start private (never shared by themselves), show the title
--   of your addon, and the user can take your last batch back. NBK says in the chat what
--   you added; you need not.

local _, V3 = ...
local Names, Classes, Blacklist = V3.Names, V3.Classes, V3.Blacklist

local MAJOR, MINOR = "LibNBKApi-1.0", 3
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
function Api:GetPlayerKey(name, realm) return Names.Key(Names.FromUnitName(name, realm)) end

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

-- ─── Language ───────────────────────────────────────────────────────────

-- A client in a language NBK has no texts for: NBK speaks English there
function Api:GetLanguage()
    local current = V3.Locale.Current()
    for _, l in ipairs(V3.Locale.Available()) do if l[1] == current then return current end end
    return "enUS"
end

-- ─── Settings ───────────────────────────────────────────────────────────

function Api:RegisterSettingsPage(addon, page) return V3.External.Register(addon, page) end
function Api:RefreshSettingsPage(addon) return V3.External.Refresh(addon) end
function Api:OpenSettingsPage(addon) return V3.External.Open(addon) end

-- ─── Adding ─────────────────────────────────────────────────────────────

function Api:AddToBlacklist(addon, players, done) return V3.Foreign.Add(addon, players, done) end

-- ─── Events ─────────────────────────────────────────────────────────────

-- Many at once: only BLACKLIST_CHANGED
local BULK = { import = true, sync = true, clear = true, addons = true }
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
