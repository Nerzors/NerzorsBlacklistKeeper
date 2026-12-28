local _, V3 = ...
local Blacklist, Group, Guilds = V3.Blacklist, V3.Group, V3.Guilds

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

local guilded = {}

function V3.WarnEntry(key) return Blacklist.Find(key) or guilded[key] end

local function guildHit(m)
    if not V3.Settings.Get("guilds.warn") or Blacklist.Find(m.key) then return false end
    local g, gkey
    if m.unit then g, gkey = Guilds.ForUnit(m.unit) end
    if not g then
        local name, realm = Guilds.OfPlayer(m.key)
        if name then g, gkey = Guilds.Get(name, realm) end
    end
    if not g then return false end
    local entry = { name = m.name, realm = m.realm, class = m.class, reason = g.reason, guild = g }
    guilded[m.key] = entry
    if not hit(m.key, entry) then return false end
    Guilds.Seen(gkey)
    return true
end

local AGAIN = 3

V3.On("GROUP_JOINED", function(m)
    local entry = Blacklist.Find(m.key)
    if entry then
        if hit(m.key, entry) then Blacklist.Seen(m.name, m.realm, m.unit) end
        return
    end
    if not guildHit(m) then
        C_Timer.After(AGAIN, function()
            local now = Group.Find(m.key)
            if now and guildHit(now) then send() end
        end)
    end
end)
V3.On("GROUP_CHANGED", send)

V3.On("GUILD_KNOWN", function(playerKey)
    local m = Group.Find(playerKey)
    if m and guildHit(m) then send() end
end)

V3.On("GROUP_LEFT", function()
    V3.db.state.warned = nil
    hits, guilded = {}, {}
end)

V3.On("BLACKLIST_ADDED", function(key, entry, why)
    if not Group.Find(key) then return end
    if why == "import" or why == "sync" or why == "addon" or why == "addons" then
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
