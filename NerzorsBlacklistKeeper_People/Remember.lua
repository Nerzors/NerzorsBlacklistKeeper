local V3 = _G.NBK
if not V3 then return end
local Names, Classes, Blacklist, History, S = V3.Names, V3.Classes, V3.Blacklist, V3.History, V3.Settings

local Remember = {}
V3.Remember = Remember

local NONE = {}
local FIELDS = { rating = "number", notes = "string", zone = "string", run = "string", class = "string", role = "string" }

local function entries() return V3.db and V3.db.remember or NONE end

function Remember.All() return entries() end
function Remember.Find(key) return key and entries()[key] or nil end
function Remember.Count()
    local n = 0
    for _ in pairs(entries()) do n = n + 1 end
    return n
end

local function rating(n)
    n = tonumber(n)
    if not n then return S.Get("remember.rating") end
    return math.max(1, math.min(5, math.floor(n + 0.5)))
end
Remember.Rating = rating

local function zone() return GetRealZoneText() or "" end

local moved = {}

function Remember.Add(o)
    if not V3.db then return nil, "not ready" end
    local key, name, realm = Names.Key(o.name, o.realm)
    if not key then return nil, "invalid name" end
    if entries()[key] then return nil, "already remembered" end
    local entry = {
        name = name, realm = realm,
        class = o.class or Classes.Find(key, o.unit),
        role = o.role,
        rating = rating(o.rating),
        notes = o.notes or "",
        zone = o.zone or zone(),
        run = o.run or Names.CurrentRun(),
        addedAt = time(),
        addedBy = Names.PlayerFull(),
    }
    local record
    local listed = Blacklist.Find(key)
    if listed then entry.guid, entry.formerNames = listed.guid, listed.formerNames end
    V3.Batch(function()
        if listed and Blacklist.RemoveKey(key, { why = "remember" }) then
            local top = History.Manual()[1]
            if top and top.key == key then record = top end
        end
        entries()[key] = entry
        moved[key] = nil
        V3.Changed("REMEMBER_CHANGED")
    end)
    return entry, key, record
end

function Remember.Update(key, fields)
    local entry = Remember.Find(key)
    if not entry then return false end
    local changed = false
    for field, value in pairs(fields) do
        local kind = FIELDS[field]
        if not kind then error("no such field: " .. tostring(field), 2) end
        if type(value) ~= kind then error(("%s: %s expected, got %s"):format(field, kind, type(value)), 2) end
        if field == "rating" then value = rating(value) end
        if value == "" and (field == "class" or field == "role") then value = nil end
        if entry[field] ~= value then
            entry[field] = value
            changed = true
        end
    end
    if changed then V3.Changed("REMEMBER_CHANGED") end
    return changed
end

function Remember.Remove(keys)
    local gone = {}
    for _, key in ipairs(keys) do
        local entry = Remember.Find(key)
        if entry then
            entries()[key] = nil
            gone[#gone + 1] = { key = key, entry = entry }
        end
    end
    if #gone > 0 then V3.Changed("REMEMBER_CHANGED") end
    return gone
end

function Remember.Put(list, o)
    if not V3.db then return end
    for _, item in ipairs(list) do
        if not Blacklist.Find(item.key) and (o and o.replace or not entries()[item.key]) then entries()[item.key] = item.entry end
    end
    V3.Changed("REMEMBER_CHANGED")
end

function Remember.Clear()
    local n = 0
    for key in pairs(entries()) do entries()[key] = nil; n = n + 1 end
    V3.Changed("REMEMBER_CHANGED")
    return n
end

function Remember.SetGuid(key, guid)
    local entry = entries()[key]
    if entry and type(guid) == "string" then entry.guid = guid end
end

function Remember.Rename(oldKey, name, realm, guid)
    if not V3.db then return nil, "not ready" end
    local entry = entries()[oldKey]
    if not entry then return nil, "not found" end
    local key, n, r = Names.Key(name, realm)
    if not key then return nil, "invalid name" end
    if key == oldKey then return nil, "same name" end
    local other = entries()[key]
    local moved = {}
    for field, value in pairs(entry) do moved[field] = value end
    moved.formerNames = Names.AddFormer(entry.formerNames, entry.name, entry.realm)
    moved.name, moved.realm, moved.guid = n, r, guid or entry.guid
    if other then
        moved.notes = Names.JoinNotes(entry.notes, other.notes)
        moved.addedAt = math.min(entry.addedAt or time(), other.addedAt or time())
        moved.class = moved.class or other.class
    end
    entries()[oldKey], entries()[key] = nil, moved
    V3.Changed("REMEMBER_CHANGED")
    return key
end

V3.On("BLACKLIST_ADDED", function(key, _, why)
    local entry = Remember.Find(key)
    if not entry then return end
    entries()[key] = nil
    moved[key] = entry
    V3.Changed("REMEMBER_CHANGED")
    V3.Fire("REMEMBER_MOVED", key, entry, why)
end)
V3.On("BLACKLIST_REMOVED", function(key, _, info)
    local entry = moved[key]
    if not entry or info.why ~= "undo" then return end
    moved[key] = nil
    Remember.Put({ { key = key, entry = entry } })
end)

V3.On("SETTING_CHANGED", function(id)
    if id == "remember.enabled" then V3.Changed("REMEMBER_CHANGED") end
end)

local function star(file, size)
    local ui = V3.UI
    local c = ui:Theme().star
    local r, g, b = math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)
    return ("|T%s:%d:%d:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(ui:File(file), size, size, r, g, b)
end

function Remember.Stars(n, size)
    local t = {}
    n = tonumber(n) or 0
    for i = 1, 5 do t[i] = star(i <= n and "star" or "star-empty", size) end
    return table.concat(t)
end

function Remember.Mark() return star("star", 0) end

V3.Classes.AddSource(function(key) local e = Remember.Find(key); return e and e.class end)
V3.Search.AddSource(Remember.All)
V3.Guids.AddList("remember", { find = Remember.Find, all = Remember.All, setGuid = Remember.SetGuid, rename = Remember.Rename })
