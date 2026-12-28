local _, V3 = ...
local Names, Blacklist, Modules = V3.Names, V3.Blacklist, V3.Modules

local Foreign = {}
V3.Foreign = Foreign

local TOGETHER = 1

local OWN = { [V3.name] = true }
for _, k in ipairs({ "Store", "RememberMe", "Recents", "ChatFilters" }) do OWN[V3.name .. "_" .. k] = true end
for _, m in ipairs(Modules.LIST) do OWN[m.folder] = true end

function Foreign.Check(addon)
    if type(addon) ~= "string" then return "addon: the name of your folder expected, got " .. type(addon) end
    if OWN[addon] then return "addon: \"" .. addon .. "\" is part of NBK" end
    if not Modules.Exists(addon) then return "addon: there is no addon folder \"" .. addon .. "\"" end
end

function Foreign.Meta(addon, field)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local ok, v = pcall(get, addon, field)
    if ok and type(v) == "string" and v:find("%S") then return v end
end

local titles = {}
function Foreign.SetTitle(addon, title) titles[addon] = title end

function Foreign.Title(addon)
    local t = titles[addon] or Foreign.Meta(addon, "Title") or addon
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|", ""):match("^%s*(.-)%s*$")
    return (t == "" or #t > 80) and addon or t
end

local function record(addon, make)
    local all = V3.db and V3.db.external
    if not all then return nil end
    if make and not all[addon] then all[addon] = {} end
    return all[addon]
end

function Foreign.May(addon)
    local r = record(addon)
    return r and r.may
end
function Foreign.Known()
    local t = {}
    for addon, r in pairs(V3.db and V3.db.external or {}) do if r.may ~= nil then t[#t + 1] = addon end end
    table.sort(t)
    return t
end

local function tell(done, status, r)
    if not done then return end
    local ok, err = pcall(done, { status = status, added = r and r.added or 0, listed = r and r.listed or 0, invalid = r and r.invalid or 0 })
    if not ok then pcall(geterrorhandler(), err) end
end

local open = {}

local function put(addon, players, done)
    local title, r, first = Foreign.Title(addon), { added = 0, listed = 0, invalid = 0 }, nil
    local me, keys = Names.UnitKey("player"), {}
    V3.Batch(function()
        for _, p in ipairs(players) do
            local name, realm = Names.FromUnitName(p.name, p.realm)
            local key = Names.Key(name, realm)
            if not key or key == me then
                r.invalid = r.invalid + 1
            elseif Blacklist.Find(key) or V3.Remember and V3.Remember.Find(key) then
                r.listed = r.listed + 1
            else
                local entry = Blacklist.Add({
                    name = name, realm = realm, class = p.class, reason = p.reason, notes = p.notes,
                    zone = "",
                    mute = p.mute, addedAt = p.addedAt,
                    shareable = false,
                    source = title, why = #players > 1 and "addons" or "addon",
                })
                if entry then
                    r.added, first = r.added + 1, first or entry
                    keys[#keys + 1] = key
                else
                    r.invalid = r.invalid + 1
                end
            end
        end
    end)
    if r.added > 0 then
        local rec, batch = record(addon, true), open[addon]
        if not batch then
            batch = { n = 0, entry = first }
            open[addon] = batch
            rec.last = { at = time(), keys = {} }
            C_Timer.After(TOGETHER, function()
                open[addon] = nil
                V3.Fire("FOREIGN_ADDED", title, batch.n, batch.entry)
            end)
        end
        batch.n = batch.n + r.added
        for _, key in ipairs(keys) do rec.last.keys[#rec.last.keys + 1] = key end
        V3.Fire("FOREIGN_CHANGED")
    end
    tell(done, "done", r)
end

local waiting, order = {}, {}
local unanswered = {}
local asking, awake

local function settle(addon, may)
    local list = waiting[addon]
    waiting[addon] = nil
    for i, a in ipairs(order) do if a == addon then table.remove(order, i) break end end
    for _, w in ipairs(list or {}) do
        if may then put(addon, w[1], w[2]) else tell(w[2], may == false and "denied" or "unanswered") end
    end
end

local function ask()
    local addon = order[1]
    if asking or not addon or not awake or InCombatLockdown() then return end
    asking = addon
    local n = 0
    for _, w in ipairs(waiting[addon]) do n = n + #w[1] end
    V3.Fire("FOREIGN_ASK", Foreign.Title(addon), n, function(may)
        if asking ~= addon then return end
        asking = nil
        if waiting[addon] then
            if may == nil then unanswered[addon] = true; settle(addon) else Foreign.SetMay(addon, may) end
        end
        C_Timer.After(0, ask)
    end)
end
V3.WhenAwake(function() awake = true; ask() end)
V3.OnGame("PLAYER_REGEN_ENABLED", ask)

function Foreign.SetMay(addon, on)
    local r = record(addon, true)
    if not r then return end
    r.may = on and true or false
    unanswered[addon] = nil
    settle(addon, r.may)
    V3.Fire("FOREIGN_CHANGED")
end

local FIELDS = { { "realm", "string" }, { "reason", "string" }, { "notes", "string" }, { "class", "string" }, { "mute", "boolean" }, { "addedAt", "number" } }

function Foreign.Add(addon, players, done)
    local problem = Foreign.Check(addon)
    if problem then return nil, problem end
    if type(players) ~= "table" then return nil, "players: table expected, got " .. type(players) end
    if done ~= nil and type(done) ~= "function" then return nil, "done: function expected, got " .. type(done) end
    if #players == 0 then return nil, "players: empty" end
    if not V3.db then return nil, "not ready" end
    local list = {}
    for i, p in ipairs(players) do
        if type(p) ~= "table" then return nil, ("players[%d]: table expected, got %s"):format(i, type(p)) end
        local q = { name = p.name }
        for _, f in ipairs(FIELDS) do
            local field, kind = f[1], f[2]
            local v = p[field]
            if Names.IsSecret(v) then
                if field == "realm" then q.name = nil end
            elseif v ~= nil and type(v) ~= kind then
                return nil, ("players[%d].%s: %s expected, got %s"):format(i, field, kind, type(v))
            else
                q[field] = v
            end
        end

        if q.addedAt and not (q.addedAt > 0 and q.addedAt <= time()) then q.addedAt = nil end
        list[i] = q
    end
    local may = Foreign.May(addon)
    if may then put(addon, list, done)
    elseif may == false then tell(done, "denied")
    elseif unanswered[addon] then tell(done, "unanswered")
    else
        if not waiting[addon] then waiting[addon] = {}; order[#order + 1] = addon end
        table.insert(waiting[addon], { list, done })
        C_Timer.After(0, ask)
    end
    return true
end

function Foreign.Last(addon)
    local r = record(addon)
    local last = r and r.last
    if not last or not last.keys or #last.keys == 0 then return 0 end
    return #last.keys, last.at
end

function Foreign.TakeBack(addon)
    local r, n = record(addon), 0
    if Foreign.Last(addon) == 0 then return 0 end
    local keys = r.last.keys
    r.last = nil
    V3.Batch(function()
        for _, key in ipairs(keys) do if Blacklist.RemoveKey(key, { why = "undo" }) then n = n + 1 end end
    end)
    V3.Fire("FOREIGN_CHANGED")
    return n
end

local function keep(key)
    for _, r in pairs(V3.db.external) do
        for i, k in ipairs(r.last and r.last.keys or {}) do
            if k == key then table.remove(r.last.keys, i); V3.Fire("FOREIGN_CHANGED") break end
        end
    end
end
V3.On("BLACKLIST_REMOVED", keep)
V3.On("BLACKLIST_RENAMED", keep)
V3.On("BLACKLIST_UPDATED", function(key, _, fields)
    for _, field in ipairs(fields) do if field == "lastSeen" then return end end
    keep(key)
end)
