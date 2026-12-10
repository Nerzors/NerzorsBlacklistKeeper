local _, V3 = ...
local DEFAULTS = V3.DEFAULTS
local copy = V3.Database.Copy

local Settings = {}
V3.Settings = Settings

local function default(id)
    local d = DEFAULTS[id]
    if d == nil then error("unknown setting: " .. tostring(id), 3) end
    return d
end

local function equal(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

function Settings.Get(id)
    local d = default(id)
    local v = V3.db and V3.db.settings[id]
    if type(v) ~= type(d) then v = d end
    return copy(v)
end

function Settings.Set(id, value)
    local d = default(id)
    if type(value) ~= type(d) then
        error(("setting %s: %s expected, got %s"):format(id, type(d), type(value)), 2)
    end
    if not V3.db or equal(Settings.Get(id), value) then return false end
    if equal(value, d) then V3.db.settings[id] = nil
    else V3.db.settings[id] = copy(value) end
    V3.Fire("SETTING_CHANGED", id, copy(value))
    return true
end

function Settings.Default(id) return copy(default(id)) end
function Settings.IsChanged(id) return not equal(Settings.Get(id), default(id)) end
function Settings.Reset(id) return Settings.Set(id, Settings.Default(id)) end
