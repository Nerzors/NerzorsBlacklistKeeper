local _, V3 = ...
local Names, Blacklist, Ignore = V3.Names, V3.Blacklist, V3.Ignore

local Import = {}
V3.IgnoreImport = Import

local WAIT = 10
local waiting, seq = {}, 0
local queue, asking = {}, false

local function auto() return V3.Settings.Get("ignore.autoImport") end
local function wanted() return V3.Settings.Get("ignore.ask") and not auto() end

local next_

local function answered(name, yes, stop)
    if yes then Ignore.Import({ name }, "ask") end
    if stop then
        queue, waiting, asking = {}, {}, false
        V3.Settings.Set("ignore.ask", false)
        V3.Fire("IGNORE_ASK_OFF")
        return
    end
    next_()
end

function next_()
    local name
    repeat
        name = table.remove(queue, 1)
    until not name or (wanted() and not Blacklist.Has(name))
    asking = name ~= nil
    if not name then return end
    local done = false
    V3.Fire("IGNORE_ASK", name, function(yes, stop)
        if done then return end
        done = true
        answered(name, yes, stop)
    end)
end

local function check()
    if not next(waiting) then return end
    if not wanted() then waiting = {} return end
    local now, keys, found = GetTime(), Ignore.Keys(), {}
    for key, w in pairs(waiting) do
        if keys[key] then
            waiting[key] = nil
            found[#found + 1] = { full = keys[key], seq = w.seq }
        elseif now - w.at > WAIT then
            waiting[key] = nil
        end
    end
    table.sort(found, function(a, b) return a.seq < b.seq end)
    for _, f in ipairs(found) do
        local there = false
        for _, name in ipairs(queue) do if name == f.full then there = true end end
        if not there then queue[#queue + 1] = f.full end
    end
    if not asking then next_() end
end

local function onCall(arg)
    if Ignore.ownCall or not wanted() or not Ignore.IsReady() then return end
    local key = Names.Key(arg)
    if not key then return end

    local c = Ignore.Character(false)
    local rec = c and c.names[key]
    if rec and (rec.first or 0) < time() - 1 then return end
    seq = seq + 1
    waiting[key] = { at = GetTime(), seq = seq }
    C_Timer.After(WAIT + 1, check)
end

function Import.Auto()
    if not auto() or not Ignore.IsReady() then return 0 end
    local c, fulls = Ignore.Character(false), {}
    for _, name in ipairs(Ignore.Untracked()) do
        local key = Names.Key(name)
        local rec = c and key and c.names[key]

        if key and not (rec and rec.noBlacklist) and not Ignore.Probing(key) then fulls[#fulls + 1] = name end
    end
    if #fulls == 0 then return 0 end
    return Ignore.Import(fulls, "auto")
end

local function update()
    if auto() then waiting = {}; Import.Auto() else check() end
end

V3.On("IGNORE_UPDATED", update)
V3.On("SETTING_CHANGED", function(id, on) if id == "ignore.autoImport" and on then update() end end)

V3.On("BLACKLIST_REMOVED", function(key)
    for _, c in pairs(V3.db.ignore.chars) do
        if c.names[key] then c.names[key].noBlacklist = true end
    end
end)

V3.WhenAwake(function()
    if not Ignore.Available() then return end
    for _, fn in ipairs({ "AddOrDelIgnore", "AddIgnore" }) do
        if type(C_FriendList[fn]) == "function" then

            pcall(hooksecurefunc, C_FriendList, fn, function(arg) pcall(onCall, arg) end)
        end
    end
end)
