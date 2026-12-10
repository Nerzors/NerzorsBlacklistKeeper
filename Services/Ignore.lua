local _, V3 = ...
local Names, Blacklist, Reasons = V3.Names, V3.Blacklist, V3.Reasons

local Ignore = {}
V3.Ignore = Ignore

Ignore.CAP = 50

local function api()
    local C = C_FriendList
    if C and C.AddIgnore and C.DelIgnore and C.GetNumIgnores and C.GetIgnoreName then return C end
end
function Ignore.Available() return api() ~= nil end

function Ignore.List()
    local C, t = api(), {}
    for i = 1, C and C.GetNumIgnores() or 0 do
        local full = C.GetIgnoreName(i)
        if not Names.IsSecret(full) and type(full) == "string" and full ~= "" then t[#t + 1] = full end
    end
    return t
end
function Ignore.Count() return #Ignore.List() end

function Ignore.Keys()
    local t = {}
    for _, full in ipairs(Ignore.List()) do
        local key = Names.Key(full)
        if key then t[key] = full end
    end
    return t
end
function Ignore.Find(key) return key and Ignore.Keys()[key] or nil end
function Ignore.Has(name, realm) return Ignore.Find(Names.Key(name, realm)) ~= nil end

local function toSend(name, realm)
    local _, n, r = Names.Key(name, realm)
    if not n or r == "" or Names.Lower(r) == Names.Lower(Names.OwnRealm()) then return n end
    return n .. "-" .. r
end

local pending = {}
local removing = {}
local full = false

function Ignore.IsFull() return full end

Ignore.ownCall = false

local function verify()
    if not next(pending) then return end
    local keys, missed = Ignore.Keys(), {}
    for key, p in pairs(pending) do
        if not keys[key] then missed[#missed + 1] = { key = key, name = p.name, realm = p.realm } end
    end
    pending = {}
    if #missed == 0 then return end
    local wasFull = full
    full = Ignore.Count() >= Ignore.CAP
    for _, m in ipairs(missed) do
        local entry = Blacklist.Find(m.key)
        if entry and entry.ignoredByNBK then Blacklist.Update(m.key, { ignoredByNBK = false }) end
        if not full then V3.Fire("IGNORE_REFUSED", m.name, m.realm) end
    end
    if full and not wasFull then V3.Fire("IGNORE_FULL") end
end

function Ignore.Add(name, realm)
    local C = api()
    if not C then return false, "not available" end
    local key, n, r = Names.Key(name, realm)
    if not key then return false, "invalid name" end
    if Ignore.Find(key) then return true end
    if full then return false, "ignore list full" end
    pending[key] = { name = n, realm = r }
    Ignore.ownCall = true
    local ok, err = pcall(C.AddIgnore, toSend(n, r))
    Ignore.ownCall = false
    if not ok then pending[key] = nil; error(err, 0) end
    C_Timer.After(2, verify)
    return true
end

function Ignore.Remove(name, realm)
    local C, key = api(), Names.Key(name, realm)
    local listed = C and Ignore.Find(key)
    if key then pending[key] = nil end
    if not listed then return false end
    removing[key] = true
    C.DelIgnore(listed)
    return true
end

Blacklist.SetIgnoreHandler({

    added = function(entry, why)
        if why ~= "user" and why ~= "list" or entry.mute == false or not V3.Settings.Get("ignore.autoIgnore") then return end
        if not Ignore.Available() or Ignore.Has(entry.name, entry.realm) then return end
        if Ignore.Add(entry.name, entry.realm) then entry.ignoredByNBK = true end
    end,
    removed = function(entry, lift)
        if lift == nil then lift = entry.ignoredByNBK end
        return lift and Ignore.Remove(entry.name, entry.realm) or false
    end,
    restored = function(entry)
        if Ignore.Has(entry.name, entry.realm) then return end
        if not Ignore.Add(entry.name, entry.realm) then entry.ignoredByNBK = false end
    end,
})

function Ignore.Import(fulls, how)
    local entries = {}
    V3.Batch(function()
        for _, name in ipairs(fulls) do
            local entry = Blacklist.Add({ name = name, reason = Reasons.IMPORTED, why = "ignoreList" })
            if entry then
                entry.ignoredByNBK = false
                entries[#entries + 1] = entry
            end
        end
    end)
    V3.Fire("IGNORE_IMPORTED", entries, how or "user")
    return #entries
end

function Ignore.Untracked()
    local t = {}
    for _, name in ipairs(Ignore.List()) do
        if not Blacklist.Has(name) then t[#t + 1] = name end
    end
    return t
end

function Ignore.RemoveKeys(keys, alsoBlacklist, how)
    local count, gone = 0, 0
    V3.Batch(function()
        for _, key in ipairs(keys) do
            if Ignore.Remove(Ignore.Find(key)) then count = count + 1 end
            if Blacklist.Find(key) then

                Blacklist.Update(key, { ignoredByNBK = false })
                if alsoBlacklist and Blacklist.RemoveKey(key, { lift = false, why = "ignoreList" }) then gone = gone + 1 end
            end
        end
    end)
    V3.Fire("IGNORE_REMOVED", count, gone, how or "user")
    return count, gone
end

local ready, how

function Ignore.IsReady() return ready == true end
function Ignore.ReadyHow() return how end

function Ignore.Character(create)
    local chars, me = V3.db and V3.db.ignore.chars, Names.PlayerFull()
    if not chars or not me then return nil end
    local c = chars[me]
    if not c and create then c = { names = {} }; chars[me] = c end
    if c and create then
        local _, class = UnitClass("player")
        c.class = class or c.class
    end
    return c
end

local function snapshot()
    local c = Ignore.Character(true)
    if not c then return {} end
    local now, keys, vanished = time(), Ignore.Keys(), {}
    c.firstScanAt = c.firstScanAt or now
    for key, name in pairs(keys) do
        local rec = c.names[key]
        if rec then rec.full = name else c.names[key] = { first = now, full = name } end
    end
    for key, rec in pairs(c.names) do
        if not keys[key] then
            if not removing[key] then vanished[#vanished + 1] = { key = key, full = rec.full or key } end
            removing[key] = nil
            c.names[key] = nil
        end
    end
    c.scannedAt = now
    return vanished
end

function Ignore.Rows()
    local t, c = {}, Ignore.Character(false)
    for key, name in pairs(Ignore.Keys()) do
        local _, n, r = Names.Key(name)
        local rec, entry = c and c.names[key], Blacklist.Find(key)
        t[#t + 1] = {
            key = key, full = name, name = entry and entry.name or n, realm = entry and entry.realm or r,
            class = entry and entry.class, entry = entry, since = rec and rec.first,

            before = rec ~= nil and c.firstScanAt ~= nil and rec.first <= c.firstScanAt,
        }
    end
    table.sort(t, function(a, b) return a.key < b.key end)
    return t
end

local WINDOW = 10
local messages, lastMessage, waiting, gone = 0, 0, false, nil

local function report(list)
    local fulls, keys = {}, {}
    for _, v in ipairs(list) do
        V3.db.ignore.deleted[v.key] = time()
        fulls[#fulls + 1] = v.full
        if Blacklist.Find(v.key) then keys[#keys + 1] = v.key end
    end
    V3.Fire("IGNORE_DELETED", fulls, keys)
end

local function match()
    if messages == 0 then return end
    if time() - lastMessage > WINDOW then messages = 0 return end
    if not gone or time() - gone.at > WINDOW then return end
    local list, seen = gone.list, messages
    messages, gone = 0, nil
    if #list <= seen then report(list) end
end

local function onSystemMessage(msg)
    if Names.IsSecret(msg) or type(msg) ~= "string" or not ERR_IGNORE_DELETED or msg ~= ERR_IGNORE_DELETED then return end
    messages, lastMessage = messages + 1, time()
    if waiting then return end
    waiting = true
    C_Timer.After(1, function() waiting = false; match() end)
end

function Ignore.ForgetDeleted(keys)
    for _, key in ipairs(keys) do Blacklist.Update(key, { ignoredByNBK = false }) end
    return Blacklist.RemoveKeys("deleted", keys)
end

local function delivered(by)
    if not ready then ready, how = true, by end
    if full and Ignore.Count() < Ignore.CAP then full = false end
    local vanished = snapshot()
    if #vanished > 0 then gone = { at = time(), list = vanished } end
    match()
    V3.Fire("IGNORE_UPDATED")
    V3.Changed("IGNORE_CHANGED")
end

local RETRY = { 2, 5, 15, 30 }
local retrying = false

local function request()
    if ready then return end
    Ignore.Character(true)
    if (api().GetNumIgnores() or 0) > 0 then delivered("there") return end
    if C_FriendList.ShowFriends then C_FriendList.ShowFriends() end
end
Ignore.Request = function() if api() then request() end end

local function retry()
    if retrying then return end
    retrying = true
    for _, s in ipairs(RETRY) do C_Timer.After(s, request) end
end

V3.WhenAwake(function()
    if not api() then return end
    V3.OnGame("IGNORELIST_UPDATE", function() delivered("IGNORELIST_UPDATE") end)

    V3.OnGame("FRIENDLIST_UPDATE", function() if not ready then delivered("FRIENDLIST_UPDATE") end end)
    V3.OnGame("CHAT_MSG_SYSTEM", onSystemMessage)
    V3.OnGame("PLAYER_ENTERING_WORLD", function() request(); retry() end)
    request()
    if not ready then retry() end
end)
