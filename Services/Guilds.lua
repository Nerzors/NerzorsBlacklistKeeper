local _, V3 = ...
local Names, Reasons = V3.Names, V3.Reasons

local Guilds = {}
V3.Guilds = Guilds

local NONE = {}
local secret = Names.IsSecret
local function forever() return V3.flavor == "forever" end
local function entries() return V3.db and V3.db.guilds or NONE end
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

function Guilds.Key(name, realm)
    if secret(name) or secret(realm) or type(name) ~= "string" then return nil end
    name = trim(name:gsub("@", ""))
    if name == "" then return nil end
    if forever() then return Names.Lower(name) .. "@", name, "" end
    realm = type(realm) == "string" and Names.CleanRealm(realm) or ""
    if realm == "" then realm = Names.OwnRealm() end
    return Names.Lower(name) .. "@" .. Names.Lower(realm), name, realm
end

function Guilds.All() return entries() end
function Guilds.Find(key) return key and entries()[key] or nil end
function Guilds.Get(name, realm)
    local key = Guilds.Key(name, realm)
    local entry = Guilds.Find(key)
    if entry then return entry, key end
end
function Guilds.Count()
    local n = 0
    for _ in pairs(entries()) do n = n + 1 end
    return n
end

function Guilds.Text(entry)
    if Names.Streaming() then return Names.Hide(entry.name) end
    local realm = entry.realm or ""
    if realm == "" or Names.Lower(realm) == Names.Lower(Names.OwnRealm()) then return entry.name end
    return entry.name .. "-" .. realm
end

local FIELDS = { reason = "string", notes = "string", shareable = "boolean" }

function Guilds.Clean(record)
    local t = {}
    for field, kind in pairs(V3.Schema.GUILD) do
        if type(record[field]) == (kind:gsub("!", "")) then t[field] = record[field] end
    end
    return t
end

function Guilds.Add(o)
    if not V3.db then return nil, "not ready" end
    local key, name, realm = Guilds.Key(o.name, o.realm)
    if not key then return nil, "invalid name" end
    if entries()[key] then return nil, "already listed" end
    local entry = {
        name = name, realm = realm,
        reason = Reasons.Key(o.reason),
        notes = o.notes or "",
        addedAt = time(),
        addedBy = Names.PlayerFull(),
        shareable = o.shareable == nil and V3.Settings.Get("sync.shareNew") or o.shareable == true,
        encounterCount = 0,
    }
    entries()[key] = entry
    V3.Fire("GUILD_ADDED", key, entry, o.why or "user")
    V3.Changed("GUILDS_CHANGED")
    return entry, key
end

function Guilds.Put(record, o)
    o = o or NONE
    if not V3.db then return nil, "not ready" end
    local key, name, realm = Guilds.Key(record.name, record.realm)
    if not key then return nil, "invalid name" end
    local old = entries()[key]
    if old and not o.replace then return nil, "already listed" end
    local entry = Guilds.Clean(record)
    entry.name, entry.realm = name, realm
    entry.reason = Reasons.Key(entry.reason)
    entry.notes = entry.notes or ""
    entry.addedAt = entry.addedAt or time()
    if entry.encounterCount == nil then entry.encounterCount = 0 end
    entries()[key] = entry
    if old then V3.Fire("GUILD_UPDATED", key, entry) else V3.Fire("GUILD_ADDED", key, entry, o.why or "import") end
    V3.Changed("GUILDS_CHANGED")
    return entry, key
end

function Guilds.Update(key, fields)
    local entry = Guilds.Find(key)
    if not entry then return false end
    local changed = false
    for field, value in pairs(fields) do
        local kind = FIELDS[field]
        if not kind then error("no such field: " .. tostring(field), 2) end
        if type(value) ~= kind then error(("%s: %s expected, got %s"):format(field, kind, type(value)), 2) end
        if field == "reason" then value = Reasons.Key(value) end
        if entry[field] ~= value then entry[field] = value; changed = true end
    end
    if changed then
        V3.Fire("GUILD_UPDATED", key, entry)
        V3.Changed("GUILDS_CHANGED")
    end
    return changed
end

function Guilds.Remove(keys)
    local gone = {}
    for _, key in ipairs(keys) do
        local entry = Guilds.Find(key)
        if entry then
            entries()[key] = nil
            gone[#gone + 1] = { key = key, entry = entry }
            V3.Fire("GUILD_REMOVED", key, entry)
        end
    end
    if #gone > 0 then V3.Changed("GUILDS_CHANGED") end
    return gone
end

function Guilds.Clear()
    local keys = {}
    for key in pairs(entries()) do keys[#keys + 1] = key end
    return #Guilds.Remove(keys)
end

local AGAIN = 3600
function Guilds.Seen(key)
    local entry = Guilds.Find(key)
    if not entry then return end
    local now = time()
    if not entry.lastSeen or now - entry.lastSeen >= AGAIN then entry.encounterCount = (entry.encounterCount or 0) + 1 end
    entry.lastSeen = now
end

local seen = {}

function Guilds.OfUnit(unit)
    if type(GetGuildInfo) ~= "function" then return nil end
    local ok, name, _, _, realm = pcall(GetGuildInfo, unit)
    if not ok or secret(name) or secret(realm) or type(name) ~= "string" or name == "" then return nil end
    if forever() or type(realm) ~= "string" then realm = "" end
    local player = Names.UnitKey(unit)
    if player then
        local before = seen[player]
        seen[player] = { name = name, realm = realm }
        if not before or before.name ~= name or before.realm ~= realm then V3.Fire("GUILD_KNOWN", player, name, realm) end
    end
    return name, realm
end

function Guilds.OfPlayer(playerKey)
    local g = playerKey and seen[playerKey]
    if g then return g.name, g.realm end
end

function Guilds.ForUnit(unit)
    local name, realm = Guilds.OfUnit(unit)
    if not name then return nil end
    return Guilds.Get(name, realm)
end

V3.WhenAwake(function()
    V3.OnGame("UPDATE_MOUSEOVER_UNIT", function() pcall(Guilds.OfUnit, "mouseover") end)
    V3.OnGame("PLAYER_TARGET_CHANGED", function() pcall(Guilds.OfUnit, "target") end)
end)

function Guilds.ForWho(text)
    if secret(text) or type(text) ~= "string" or text == "" then return nil end
    local wanted = Names.Lower(trim(text))
    local own = Names.Lower(Names.OwnRealm())
    for key, entry in pairs(entries()) do
        local realm = Names.Lower(entry.realm or "")
        local written = Names.Lower(entry.name)
        if realm ~= "" and realm ~= own then written = written .. " " .. realm end
        if written == wanted then return entry, key end
    end
end
