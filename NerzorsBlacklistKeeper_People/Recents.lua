local V3 = _G.NBK
if not V3 then return end
local Names, Group, S = V3.Names, V3.Group, V3.Settings

local Recents = {}
V3.Recents = Recents

local NONE = {}

local function store()
    local db = V3.db and V3.db.recents
    if not db then return nil end
    if S.Get("recents.scope") ~= "char" then return db.account end
    local me = Names.PlayerFull()
    db.chars[me] = db.chars[me] or {}
    return db.chars[me]
end

local function keyOf(e) return (Names.Key(e.name, e.realm)) end

function Recents.All()
    local t = {}
    for i, e in ipairs(store() or NONE) do t[i] = e end
    table.sort(t, function(a, b)
        if (a.lastSeen or 0) ~= (b.lastSeen or 0) then return (a.lastSeen or 0) > (b.lastSeen or 0) end
        return Names.Lower(a.name) < Names.Lower(b.name)
    end)
    return t
end
function Recents.Map()
    local t = {}
    for _, e in ipairs(store() or NONE) do
        local key = keyOf(e)
        if key then t[key] = e end
    end
    return t
end
function Recents.Find(key)
    if not key then return nil end
    for _, e in ipairs(store() or NONE) do if keyOf(e) == key then return e end end
end
function Recents.Count() return #(store() or NONE) end

local function trim(list)
    while #list > S.Get("recents.max") do
        local old = 1
        for i = 2, #list do if (list[i].lastSeen or 0) < (list[old].lastSeen or 0) then old = i end end
        table.remove(list, old)
    end
end

local function zone() return GetRealZoneText() or "" end

function Recents.Record(m, initial)
    local list = store()
    if not list then return end
    local e, now = Recents.Find(m.key), time()
    if e then
        if initial then return end
        e.count, e.lastSeen, e.zone = (e.count or 1) + 1, now, zone()
    else
        list[#list + 1] = { name = m.name, realm = m.realm, class = m.class, zone = zone(), count = 1, firstSeen = now, lastSeen = now }
        trim(list)
    end
    V3.Changed("RECENTS_CHANGED")
end

function Recents.Remove(keys)
    local list, gone, drop = store() or NONE, {}, {}
    for _, key in ipairs(keys) do drop[key] = true end
    for i = #list, 1, -1 do
        if drop[keyOf(list[i])] then table.insert(gone, 1, table.remove(list, i)) end
    end
    if #gone > 0 then V3.Changed("RECENTS_CHANGED") end
    return gone
end
function Recents.Put(entries)
    local list = store()
    if not list then return end
    for _, e in ipairs(entries) do
        if not Recents.Find(keyOf(e)) then list[#list + 1] = e end
    end
    trim(list)
    V3.Changed("RECENTS_CHANGED")
end
function Recents.Clear()
    local list = store() or NONE
    local n = #list
    for i = n, 1, -1 do list[i] = nil end
    V3.Changed("RECENTS_CHANGED")
    return n
end

V3.On("GROUP_JOINED", function(m, initial)
    if S.Get("recents.enabled") and not Group.IsRaid() then Recents.Record(m, initial) end
end)
V3.On("SETTING_CHANGED", function(id)
    if id == "recents.max" and store() then trim(store()) end
    if id == "recents.max" or id == "recents.scope" or id == "recents.enabled" then V3.Changed("RECENTS_CHANGED") end
end)

V3.Classes.AddSource(function(key) local e = Recents.Find(key); return e and e.class end)
V3.Search.AddSource(Recents.Map)
