local _, V3 = ...

local Modules = {}
V3.Modules = Modules

local function folder(key) return V3.name .. "_" .. key end

Modules.LIST = {
    { key = "groupFinder", folder = folder("GroupFinder"), name = "Group finder", text = "Marks and warnings in the group finder", icon = "nav-groupfinder", page = "warn", only = { retail = true, forever = true } },
    { key = "people", folder = folder("People"), name = "Remember & groups", text = "Recent groups, and good players with stars", icon = "nav-remember", page = "people" },
    { key = "chat", folder = folder("Chat"), name = "Chat filter & messages", text = "Word filter and message history", icon = "nav-chat", page = "chat" },
    { key = "ignoreManager", folder = folder("IgnoreManager"), name = "Ignore manager", text = "Ignore lists of all characters", icon = "nav-ignore", page = "ignore" },
    { key = "sync", folder = folder("Sync"), name = "Sync", text = "Share entries with friends and guild", icon = "nav-sync", page = "sync" },
}

function Modules.Get(key)
    for _, m in ipairs(Modules.LIST) do if m.key == key then return m end end
end

local C = C_AddOns

local function exists(name)
    if C and C.DoesAddOnExist then
        local ok, yes = pcall(C.DoesAddOnExist, name)
        return ok and yes == true
    end
    local info = (C and C.GetAddOnInfo) or GetAddOnInfo
    if not info then return false end
    local ok, _, title, _, _, reason = pcall(info, name)
    return ok and title ~= nil and reason ~= "MISSING"
end

Modules.Exists = exists

function Modules.Here(m) return not m.only or m.only[V3.flavor] == true end
function Modules.Installed(m) return Modules.Here(m) and exists(m.folder) end
function Modules.Loaded(m) return V3.IsAddOnLoaded(m.folder) end

local function wanted()
    local s = V3.db.state
    if type(s.modules) ~= "table" then s.modules = {} end
    return s.modules
end
V3.WhenOpen(function() if V3.db then V3.db.state.modules = nil end end)

function Modules.On(m)
    local on = wanted()[m.key]
    if on == nil then return Modules.Loaded(m) end
    return on
end

local function tell(m, on)
    local fn = C and (on and C.EnableAddOn or C.DisableAddOn) or (on and EnableAddOn or DisableAddOn)
    if fn then pcall(fn, m.folder) end
end

function Modules.Set(m, on)
    on = on and true or false
    if not Modules.Installed(m) or Modules.On(m) == on then return end
    tell(m, on)
    if on == Modules.Loaded(m) then wanted()[m.key] = nil else wanted()[m.key] = on end
    V3.Fire("MODULES_CHANGED")
end

function Modules.Pending()
    local n = 0
    for _, m in ipairs(Modules.LIST) do if Modules.On(m) ~= Modules.Loaded(m) then n = n + 1 end end
    return n
end

function Modules.Discard()
    for _, m in ipairs(Modules.LIST) do
        if Modules.On(m) ~= Modules.Loaded(m) then tell(m, Modules.Loaded(m)) end
    end
    V3.db.state.modules = nil
    V3.Fire("MODULES_CHANGED")
end
