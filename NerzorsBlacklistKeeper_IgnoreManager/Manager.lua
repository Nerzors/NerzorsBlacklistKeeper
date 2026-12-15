local V3 = _G.NBK
if not V3 then return end
local Names, Blacklist, Ignore, S = V3.Names, V3.Blacklist, V3.Ignore, V3.Settings

local Manager = {}
V3.IgnoreManager = Manager

local NONE = {}

local function db() return V3.db and V3.db.ignore end
local function me() return Names.PlayerFull() end
local function queue(create)
    local ig = db()
    if not ig then return NONE end
    if type(ig.queue) ~= "table" then ig.queue = {} end
    return ig.queue
end
local function deletedAt(key) local ig = db(); return ig and ig.deleted[key] or nil end

function Manager.Chars()
    local t, own = {}, me()
    for key, c in pairs(db() and db().chars or NONE) do
        local name, realm = key:match("^(.-)%-(.*)$")
        t[#t + 1] = { key = key, name = name or key, realm = realm or "", class = c.class, me = key == own, scannedAt = c.scannedAt, rec = c }
    end
    table.sort(t, function(a, b)
        if a.me ~= b.me then return a.me end
        return Names.Lower(a.key) < Names.Lower(b.key)
    end)
    return t
end

function Manager.Forget(charKey)
    local ig = db()
    if not ig or charKey == me() or not ig.chars[charKey] then return false end
    ig.chars[charKey] = nil
    queue()[charKey] = nil
    V3.Fire("IGNORE_PLANNED"); V3.Changed("IGNORE_CHANGED")
    return true
end

function Manager.CharName(c)
    if Names.Streaming() then return Names.Hide(c.name) end
    if c.realm == "" or Names.Lower(c.realm) == Names.Lower(Names.OwnRealm()) then return c.name end
    return c.name .. "-" .. c.realm
end

local function job(charKey, key) local q = queue()[charKey]; return q and q[key] or nil end

local function onList(c, key)
    if c.me then return Ignore.Find(key) ~= nil end
    return c.rec.names[key] ~= nil
end

local function gone(c, key)
    local at = deletedAt(key)
    return at ~= nil and not c.me and c.rec.names[key] ~= nil and at >= (c.scannedAt or 0)
end

local function obsolete(key, j)
    local at = deletedAt(key)
    return at ~= nil and at > (j.at or 0)
end

function Manager.State(c, key)
    if gone(c, key) then return "gone" end
    local j = job(c.key, key)
    if j and not obsolete(key, j) then return j.op, j end
    return onList(c, key) and "ignored" or "not"
end

local function first(c, key)
    local rec = c.rec.names and c.rec.names[key]
    return type(rec) == "table" and type(rec.first) == "number" and rec.first or nil
end

function Manager.Players()
    local chars, t = Manager.Chars(), {}
    local function row(key, name, realm)
        local r = t[key]
        if not r then
            local entry = Blacklist.Find(key)
            local _, n, rl = Names.Key(name, realm)
            r = { key = key, name = entry and entry.name or n or key, realm = entry and entry.realm or rl, class = entry and entry.class, entry = entry, on = 0, of = #chars, planned = 0, gone = false }
            t[key] = r
        end
        return r
    end
    for _, c in ipairs(chars) do
        local names = c.me and Ignore.Keys() or c.rec.names
        for key, v in pairs(names) do row(key, type(v) == "table" and v.full or v) end
        for key, j in pairs(queue()[c.key] or NONE) do
            if not obsolete(key, j) then row(key, j.name, j.realm) end
        end
    end
    for key, r in pairs(t) do
        for _, c in ipairs(chars) do
            local state = Manager.State(c, key)
            if state == "ignored" or state == "del" then
                r.on = r.on + 1
                local at = first(c, key)
                if at and (not r.since or at < r.since) then r.since = at end
            end
            if state == "add" or state == "del" then r.planned = r.planned + 1 end
            if state == "gone" then r.gone = true end
        end
        r.class = r.class or V3.Classes.Find(key)
    end
    return t
end

local function plan(charKey, who, op)
    local q = queue()
    q[charKey] = q[charKey] or {}
    q[charKey][who.key] = { op = op, name = who.name, realm = who.realm, at = time(), by = me() }
end
local function unplan(charKey, key)
    local q = queue()
    if not q[charKey] then return end
    q[charKey][key] = nil
    if not next(q[charKey]) then q[charKey] = nil end
end

local function changed() V3.Fire("IGNORE_PLANNED"); V3.Changed("IGNORE_CHANGED") end

function Manager.Toggle(c, who)
    local state = Manager.State(c, who.key)
    if state == "gone" then return end
    if c.me then
        if state == "ignored" then return V3.Actions.Ignore(who.key, false, who) end
        return V3.Actions.Ignore(who.key, true, who)
    end
    if state == "add" or state == "del" then unplan(c.key, who.key)
    else plan(c.key, who, state == "ignored" and "del" or "add") end
    changed()
end

function Manager.Everywhere(list, on)
    local now, planned, cancelled, undo = 0, 0, 0, {}
    V3.Batch(function()
        for _, c in ipairs(Manager.Chars()) do
            for _, who in ipairs(list) do
                local key = who.key
                if not gone(c, key) and not (deletedAt(key) and c.me) then
                    local before = job(c.key, key)
                    if c.me then
                        local there = Ignore.Find(key)
                        if on and not there then
                            if Ignore.Add(who.name, who.realm) then now = now + 1; undo[#undo + 1] = function() Ignore.Remove(Ignore.Find(key)) end end
                        elseif not on and there then
                            Ignore.Remove(there); now = now + 1
                            undo[#undo + 1] = function() Ignore.Add(there) end
                        end
                    elseif onList(c, key) == on then
                        if before then unplan(c.key, key); cancelled = cancelled + 1 end
                    elseif not (before and before.op == (on and "add" or "del")) then
                        plan(c.key, who, on and "add" or "del"); planned = planned + 1
                    end
                    if not c.me then
                        local charKey = c.key
                        undo[#undo + 1] = function()
                            local q = queue()
                            if before then q[charKey] = q[charKey] or {}; q[charKey][key] = before else unplan(charKey, key) end
                        end
                    end
                end
            end
        end
    end)
    changed()
    return now, planned, cancelled, function()
        V3.Batch(function() for i = #undo, 1, -1 do undo[i]() end end)
        changed()
    end
end

function Manager.Jobs()
    local out = {}
    for key, j in pairs(queue()[me()] or NONE) do
        if not obsolete(key, j) then out[#out + 1] = { key = key, job = j } end
    end
    table.sort(out, function(a, b) return Names.Lower(a.job.name or "") < Names.Lower(b.job.name or "") end)
    return out
end

local function dropObsolete()
    local q, own = queue(), me()
    for key, j in pairs(q[own] or NONE) do if obsolete(key, j) then q[own][key] = nil end end
    if q[own] and not next(q[own]) then q[own] = nil end
end

local function full(j) return j.realm and j.realm ~= "" and j.name .. "-" .. j.realm or j.name end

function Manager.Run(alsoOff, alsoOn)
    local q, own = queue(), me()
    local mine = q[own]
    if not mine then return 0, 0, 0, 0 end
    local done, failed, offKeys, onNames = 0, 0, {}, {}
    local count = Ignore.Count()
    V3.Batch(function()
        for key, j in pairs(mine) do
            local there = Ignore.Find(key)
            if obsolete(key, j) then
                mine[key] = nil
            elseif j.op == "del" then
                if there then Ignore.Remove(there); count = count - 1 end
                if alsoOff and Blacklist.Find(key) then offKeys[#offKeys + 1] = key end
                mine[key], done = nil, done + 1
            elseif there then
                mine[key], done = nil, done + 1
                if alsoOn and not Blacklist.Find(key) then onNames[#onNames + 1] = full(j) end
            elseif count >= Ignore.CAP or Ignore.IsFull() then
                j.failed, j.triedAt, failed = "full", time(), failed + 1
            elseif Ignore.Add(j.name, j.realm) then
                mine[key], done, count = nil, done + 1, count + 1
                if alsoOn and not Blacklist.Find(key) then onNames[#onNames + 1] = full(j) end
            else
                j.failed, j.triedAt, failed = "error", time(), failed + 1
            end
        end
        if not next(mine) then q[own] = nil end
    end)
    local off = #offKeys > 0 and Blacklist.RemoveKeys("ignoreManager", offKeys) or 0
    local onto = #onNames > 0 and Ignore.Import(onNames, "list") or 0
    changed()
    return done, failed, type(off) == "number" and off or #offKeys, onto
end

function Manager.Discard()
    local n = #Manager.Jobs()
    queue()[me()] = nil
    changed()
    return n
end

Manager.ALMOST = Ignore.CAP - 5
local MONTH = 30 * 24 * 60 * 60

local function charOf(charKey)
    for _, c in ipairs(Manager.Chars()) do if c.key == charKey then return c end end
end

function Manager.Used(c)
    if c.me then return Ignore.Count() end
    local n = 0
    for key in pairs(c.rec.names) do if not gone(c, key) then n = n + 1 end end
    for key, j in pairs(queue()[c.key] or NONE) do
        if not obsolete(key, j) then
            local on = c.rec.names[key] ~= nil and not gone(c, key)
            if j.op == "add" and not on then n = n + 1 elseif j.op == "del" and on then n = n - 1 end
        end
    end
    return n
end

function Manager.Full()
    local t = {}
    for _, c in ipairs(Manager.Chars()) do
        local used = Manager.Used(c)
        if used >= Manager.ALMOST then t[#t + 1] = { c = c, used = used } end
    end
    return t
end

local function who(key, full, at)
    local _, name, realm = Names.Key(full)
    local e = Blacklist.Find(key)
    return { key = key, name = e and e.name or name or full, realm = e and e.realm or realm or "", first = at }
end

local function byAge(list)
    table.sort(list, function(a, b)
        local x, y = a.first or math.huge, b.first or math.huge
        if x ~= y then return x < y end
        return Names.Lower(a.name) < Names.Lower(b.name)
    end)
    return list
end

function Manager.Source(charKey)
    local c, t = charOf(charKey), {}
    if not c then return t end
    local names = c.me and Ignore.Keys() or c.rec.names
    for key, v in pairs(names) do
        if not gone(c, key) then t[#t + 1] = who(key, type(v) == "table" and v.full or v, first(c, key)) end
    end
    return byAge(t)
end

function Manager.FromText(parsed)
    local t, seen, skipped, rows = {}, {}, 0, Manager.Players()
    for _, x in ipairs(parsed.entries) do
        local key, e = x.key, x.entry
        if seen[key] then
            skipped = skipped + 1
        elseif deletedAt(key) and not (rows[key] and rows[key].on > 0) then
            skipped, seen[key] = skipped + 1, true
        else
            seen[key] = true
            local w = who(key, e.realm ~= "" and e.name .. "-" .. e.realm or e.name, e.first)
            t[#t + 1] = w
        end
    end
    return byAge(t), skipped
end

function Manager.Targets(list, skip)
    local out = {}
    for _, c in ipairs(Manager.Chars()) do
        if c.key ~= skip then
            local used = Manager.Used(c)
            local t = { c = c, used = used, free = math.max(0, Ignore.CAP - used), have = 0, add = {}, noRoom = {} }
            for _, w in ipairs(list) do
                if Manager.State(c, w.key) ~= "not" then t.have = t.have + 1
                elseif #t.add < t.free then t.add[#t.add + 1] = w
                else t.noRoom[#t.noRoom + 1] = w end
            end
            out[#out + 1] = t
        end
    end
    return out
end

function Manager.Apply(targets, ticked)
    local done, planned, noRoom, undo = 0, 0, 0, {}
    V3.Batch(function()
        for _, t in ipairs(targets) do
            if ticked[t.c.key] then
                noRoom = noRoom + #t.noRoom
                if t.c.me then
                    local count = Ignore.Count()
                    for _, w in ipairs(t.add) do
                        local key = w.key
                        if Ignore.Find(key) then

                        elseif count >= Ignore.CAP or Ignore.IsFull() then
                            noRoom = noRoom + 1
                        elseif Ignore.Add(w.name, w.realm) then
                            done, count = done + 1, count + 1
                            undo[#undo + 1] = function() local x = Ignore.Find(key); if x then Ignore.Remove(x) end end
                        end
                    end
                else
                    local charKey = t.c.key
                    for _, w in ipairs(t.add) do
                        plan(charKey, w, "add"); planned = planned + 1
                        local key = w.key
                        undo[#undo + 1] = function() unplan(charKey, key) end
                    end
                end
            end
        end
    end)
    changed()
    return done, planned, noRoom, function()
        V3.Batch(function() for i = #undo, 1, -1 do undo[i]() end end)
        changed()
    end
end

function Manager.ExportEntries(from)
    local out, c = {}, from ~= "*" and charOf(from) or nil
    if from ~= "*" and not c then return out end
    for key, r in pairs(Manager.Players()) do
        local at, on = r.since, r.on > 0
        if c then
            local state = Manager.State(c, key)
            on, at = state == "ignored" or state == "del", first(c, key)
        end
        if on then out[key] = { name = r.name, realm = r.realm or "", first = at } end
    end
    return out
end

function Manager.LastSeen(key, entry)
    local t
    local function take(v) if type(v) == "number" and (not t or v > t) then t = v end end
    entry = entry or Blacklist.Find(key)
    if entry then take(entry.lastSeen); take(entry.addedAt) end
    local recent = V3.Recents and V3.Recents.Find(key)
    if recent then take(recent.lastSeen) end
    return t
end

function Manager.IsStale(r, months)
    if r.on == 0 or not r.since or (r.entry and r.entry.pinned) then return false end
    local cut = time() - months * MONTH
    return r.since < cut and (Manager.LastSeen(r.key, r.entry) or 0) < cut
end
function Manager.Months() return math.max(1, S.Get("ignore.staleMonths")) end

function Manager.ForgetGone(keys)
    local n, undo = 0, {}
    for _, c in ipairs(Manager.Chars()) do
        for _, key in ipairs(keys) do
            if gone(c, key) then
                local rec, names = c.rec.names[key], c.rec.names
                names[key], n = nil, n + 1
                undo[#undo + 1] = function() names[key] = rec end
            end
        end
    end
    changed()
    return n, function()
        for i = #undo, 1, -1 do undo[i]() end
        changed()
    end
end

local ran = false
local function atLogin()
    if ran or not Ignore.IsReady() then return end
    ran = true
    dropObsolete()
    if #Manager.Jobs() == 0 then return end
    if S.Get("ignore.autoQueue") then

        local done, failed, _, onto = Manager.Run(false, S.Get("ignore.autoQueueBlacklist"))
        V3.Print(V3.L["Ignore manager - planned changes done: %d, failed: %d"]:format(done, failed))
        if onto > 0 then V3.Print(V3.L["Put on the blacklist: %d"]:format(onto)) end
    else
        V3.Fire("IGNORE_QUEUE")
    end
end
V3.On("IGNORE_UPDATED", function() if not ran then C_Timer.After(1, atLogin) end end)

V3.WhenAwake(function()
    C_Timer.After(5, function() if not ran and #Manager.Jobs() > 0 then Ignore.Request() end end)
end)
