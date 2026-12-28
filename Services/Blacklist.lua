local _, V3 = ...
local Names, Classes, Reasons = V3.Names, V3.Classes, V3.Reasons

local Blacklist = {}
V3.Blacklist = Blacklist

local copy = V3.Database.Copy
local NONE = {}
local run

local function entries() return V3.db and V3.db.blacklist or NONE end

Blacklist.SAMPLE = "#tour"
local sample
function Blacklist.SetSample(entry) sample = entry end

function Blacklist.All() return entries() end
function Blacklist.Find(key) return key and (entries()[key] or key == Blacklist.SAMPLE and sample) or nil end

function Blacklist.Get(name, realm)
    local key = Names.Key(name, realm)
    local entry = Blacklist.Find(key)
    if entry then return entry, key end
end
function Blacklist.GetUnit(unit)
    local key = Names.UnitKey(unit)
    local entry = Blacklist.Find(key)
    if entry then return entry, key end
end
function Blacklist.Has(name, realm) return Blacklist.Get(name, realm) ~= nil end
function Blacklist.IsMuted(name, realm)
    local entry = Blacklist.Get(name, realm)
    return entry ~= nil and entry.mute ~= false
end
function Blacklist.Count()
    local n = 0
    for _ in pairs(entries()) do n = n + 1 end
    return n
end

local ignore = {}
function Blacklist.SetIgnoreHandler(handler) ignore = handler or {} end

local function ask(fn, ...)
    if not fn then return nil end
    local ok, result = pcall(fn, ...)
    if not ok then V3.Error(result); return nil end
    return result
end

function Blacklist.IgnoreAgain(entry) ask(ignore.restored, entry) end

function Blacklist.Clean(record)
    local t = {}
    for field, kind in pairs(V3.Schema.BLACKLIST) do
        if type(record[field]) == (kind:gsub("!", "")) then t[field] = record[field] end
    end
    return t
end

function Blacklist.Add(o)
    if not V3.db then return nil, "not ready" end
    local key, name, realm = Names.Key(o.name, o.realm)
    if not key then return nil, "invalid name" end
    if entries()[key] then return nil, "already blacklisted" end
    local function pick(value, default) if value == nil then return default end return value end
    local entry = {
        name = name, realm = realm,
        class = o.class or Classes.Find(key, o.unit),
        role = o.role,
        reason = Reasons.Key(o.reason),
        notes = o.notes or "",
        zone = o.zone or Names.Zone(),
        addedAt = o.addedAt or time(),
        addedBy = Names.PlayerFull(),
        mute = pick(o.mute, V3.Settings.Get("mute.new")),
        shareable = pick(o.shareable, V3.Settings.Get("sync.shareNew")),
        pinned = pick(o.pinned, false),
        encounterCount = 0,
        source = o.source,
    }
    entries()[key] = entry
    ask(ignore.added, entry, o.why or "user")
    V3.Fire("BLACKLIST_ADDED", key, entry, o.why or "user")
    V3.Changed("BLACKLIST_CHANGED")
    return entry, key
end

function Blacklist.Put(record, o)
    o = o or NONE
    if not V3.db then return nil, "not ready" end
    local key, name, realm = Names.Key(record.name, record.realm)
    if not key then return nil, "invalid name" end
    local old = entries()[key]
    if old and not o.replace then return nil, "already blacklisted" end
    local entry = o.raw and copy(record) or Blacklist.Clean(record)
    entry.name, entry.realm = name, realm
    entry.reason = Reasons.Key(entry.reason)
    if entry.encounterCount == nil then entry.encounterCount = 0 end
    if not o.raw then entry.ignoredByNBK = nil end
    if old then
        entry.ignoredByNBK = old.ignoredByNBK
        entries()[key] = entry
        V3.Fire("BLACKLIST_UPDATED", key, entry, { "*" })
    else
        entries()[key] = entry
        V3.Fire("BLACKLIST_ADDED", key, entry, o.why or "import")
    end
    V3.Changed("BLACKLIST_CHANGED")
    return entry, key
end

local SWEEPING = { autoCleanup = true, cleanup = true, clear = true, import = true }

function Blacklist.RemoveKey(key, o)
    o = o or NONE
    if not V3.db then return false, "not ready" end
    local entry = Blacklist.Find(key)
    if not entry then return false, "not found" end
    local lift = o.lift
    if lift == nil and run and SWEEPING[run.why] and not V3.Settings.Get("data.cleanupIgnores") then lift = false end
    entries()[key] = nil
    local lifted = ask(ignore.removed, entry, lift) and true or false
    if run then run.items[#run.items + 1] = { key = key, entry = copy(entry), at = time(), lifted = lifted } end
    V3.Fire("BLACKLIST_REMOVED", key, entry, { why = run and run.why or o.why or "user", lifted = lifted, run = run })
    V3.Changed("BLACKLIST_CHANGED")
    return true, entry
end
function Blacklist.Remove(name, realm, o)
    local key = Names.Key(name, realm)
    if not key then return false, "invalid name" end
    return Blacklist.RemoveKey(key, o)
end

function Blacklist.Run(why, fn)
    if run then return fn() end
    return V3.Batch(function()
        run = { why = why, at = time(), items = {} }
        local ok, result = pcall(fn)
        local done = run
        run = nil
        if #done.items > 0 then V3.Fire("BLACKLIST_RUN", done) end
        if not ok then error(result, 0) end
        return result
    end)
end

function Blacklist.RemoveKeys(why, keys)
    local n = 0
    Blacklist.Run(why, function()
        for _, key in ipairs(keys) do if Blacklist.RemoveKey(key) then n = n + 1 end end
    end)
    return n
end
function Blacklist.Clear()
    local keys = {}
    for key in pairs(entries()) do keys[#keys + 1] = key end
    return Blacklist.RemoveKeys("clear", keys)
end

function Blacklist.Update(key, fields)
    if not V3.db then return false, "not ready" end
    local entry = Blacklist.Find(key)
    if not entry then return false, "not found" end
    local changed = {}
    for field, value in pairs(fields) do
        local kind = V3.Schema.BLACKLIST[field]
        if not kind or field == "name" or field == "realm" or field == "guid" or field == "formerNames" then error("no such field: " .. tostring(field), 2) end
        if field == "reason" then value = Reasons.Key(value) end
        if type(value) ~= kind then error(("%s: %s expected, got %s"):format(field, kind, type(value)), 2) end
        if value == "" and (field == "class" or field == "role") then value = nil end
        if entry[field] ~= value then
            entry[field] = value
            changed[#changed + 1] = field
        end
    end
    if #changed == 0 then return false end
    table.sort(changed)
    V3.Fire("BLACKLIST_UPDATED", key, entry, changed)
    V3.Changed("BLACKLIST_CHANGED")
    return true
end

function Blacklist.SetGuid(key, guid)
    local entry = entries()[key]
    if entry and type(guid) == "string" then entry.guid = guid end
end

function Blacklist.Rename(oldKey, name, realm, guid)
    if not V3.db then return nil, "not ready" end
    local entry = entries()[oldKey]
    if not entry then return nil, "not found" end
    local key, n, r = Names.Key(name, realm)
    if not key then return nil, "invalid name" end
    if key == oldKey then return nil, "same name" end
    local other = entries()[key]
    V3.Batch(function()
        local moved = copy(entry)
        moved.formerNames = Names.AddFormer(entry.formerNames, entry.name, entry.realm)
        moved.name, moved.realm, moved.guid = n, r, guid or entry.guid
        if other then
            moved.notes = Names.JoinNotes(entry.notes, other.notes)
            if (moved.reason or "") == "" then moved.reason = other.reason end
            moved.addedAt = math.min(entry.addedAt or time(), other.addedAt or time())
            moved.lastSeen = math.max(entry.lastSeen or 0, other.lastSeen or 0)
            if moved.lastSeen == 0 then moved.lastSeen = nil end
            moved.encounterCount = (entry.encounterCount or 0) + (other.encounterCount or 0)
            moved.pinned = entry.pinned or other.pinned or false
            moved.class = moved.class or other.class
            Blacklist.RemoveKey(key, { why = "rename", lift = false })
        end
        entries()[oldKey], entries()[key] = nil, moved
        V3.Fire("BLACKLIST_RENAMED", oldKey, key, moved, other)
        V3.Fire("BLACKLIST_UPDATED", key, moved, { "name" })
        V3.Changed("BLACKLIST_CHANGED")
    end)
    return key
end

local PAUSE = 30 * 60

function Blacklist.Seen(name, realm, unit)
    local entry, key = Blacklist.Get(name, realm)
    if not entry then return false end
    local now, fields = time(), { "lastSeen" }
    if now - (entry.lastSeen or 0) > PAUSE then
        entry.encounterCount = (entry.encounterCount or 0) + 1
        fields = { "encounterCount", "lastSeen" }
    end
    entry.lastSeen = now

    if not entry.class and (unit or #fields > 1) then
        entry.class = Classes.Find(key, unit)
        if entry.class then table.insert(fields, 1, "class") end
    end
    V3.Fire("BLACKLIST_UPDATED", key, entry, fields)
    V3.Changed("BLACKLIST_CHANGED")
    return true
end
