local _, V3 = ...
local Blacklist, Group = V3.Blacklist, V3.Group

local KEEP = 30 * 60
local hits = {}

local function warned()
    local state = V3.db.state
    if type(state.warned) ~= "table" or type(state.warned.keys) ~= "table" then state.warned = { keys = {} } end
    return state.warned
end

local function mark(key)
    local w = warned()
    w.keys[key], w.at = true, time()
end

local function send()
    if #hits == 0 then return end
    local list = hits
    hits = {}
    if V3.Settings.Get("warn.group") then V3.Fire("GROUP_WARNING", list) end
end

local function hit(key, entry)
    if warned().keys[key] then return false end
    mark(key)
    hits[#hits + 1] = { key = key, entry = entry }
    return true
end

V3.On("GROUP_JOINED", function(m)
    local entry = Blacklist.Find(m.key)
    if entry and hit(m.key, entry) then Blacklist.Seen(m.name, m.realm, m.unit) end
end)
V3.On("GROUP_CHANGED", send)

V3.On("GROUP_LEFT", function()
    V3.db.state.warned = nil
    hits = {}
end)

V3.On("BLACKLIST_ADDED", function(key, entry, why)
    if not Group.Find(key) then return end
    if why == "import" or why == "sync" then
        hit(key, entry)
        V3.Changed("GROUP_CHANGED")
    else
        mark(key)
    end
end)

V3.WhenOpen(function()
    if not V3.db then return end
    local w = warned()
    if type(w.at) ~= "number" or time() - w.at > KEEP then V3.db.state.warned = nil end
end)
V3.WhenAwake(function()

    C_Timer.After(15, function() if not Group.InGroup() then V3.db.state.warned = nil end end)
    V3.OnGame("PLAYER_LOGOUT", function()
        if Group.InGroup() then warned().at = time() end
    end)
end)
