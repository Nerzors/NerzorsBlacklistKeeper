local _, V3 = ...
local Names, Classes = V3.Names, V3.Classes

local Group = {}
V3.Group = Group

local START = 10
local members, inGroup, isRaid, complete = {}, false, false, true
local former = {}
local started

function Group.InGroup() return inGroup end
function Group.IsRaid() return isRaid end

function Group.IsParty()
    return IsInGroup(LE_PARTY_CATEGORY_HOME) and not IsInRaid() and true or false
end
function Group.Find(key) return key and members[key] or nil end
function Group.Has(name, realm) return Group.Find(Names.Key(name, realm)) ~= nil end

function Group.Members()
    local t = {}
    for _, m in pairs(members) do t[#t + 1] = m end
    table.sort(t, function(a, b) return a.key < b.key end)
    return t
end

function Group.Former() return former end
local function gone(m, raid)
    m.wasRaid = raid
    table.insert(former, 1, m)
end

local function read()
    local found, all = {}, true
    local own = Names.UnitKey("player")
    local raid, n = IsInRaid(), GetNumGroupMembers() or 0
    for i = 1, raid and n or n - 1 do
        local unit = (raid and "raid" or "party") .. i
        if not UnitExists(unit) then
            all = false
        elseif UnitIsPlayer(unit) then
            local name, realm = Names.Unit(unit)
            if Names.IsSecret(name) or Names.IsSecret(realm) or type(name) ~= "string" or name == "" or name == (UNKNOWNOBJECT or "Unknown") then
                all = false
            else
                local key, n2, r2 = Names.Key(name, realm)
                if key and key ~= own then
                    found[key] = { key = key, name = n2, realm = r2, class = Classes.OfUnit(unit), unit = unit }
                end
            end
        end
    end
    return found, all
end

local function leave()
    local list, wasRaid = Group.Members(), isRaid
    members, inGroup, isRaid, complete = {}, false, false, true
    for i = #list, 1, -1 do gone(list[i], wasRaid) end
    V3.Fire("GROUP_LEFT", list, wasRaid)
    V3.Changed("GROUP_CHANGED")
end

local function look()
    if not IsInGroup() then
        if inGroup then leave() end
        return
    end
    local now = GetTime()
    local initial = now - started < START
    local wasIn, wasRaid = inGroup, isRaid
    local found
    inGroup, isRaid = true, IsInRaid() and true or false
    found, complete = read()
    local changed = not wasIn or wasRaid ~= isRaid
    if not wasIn then former = {} end

    for key, m in pairs(members) do
        local f = found[key]
        if f then
            m.unit, m.class = f.unit, f.class or m.class
        elseif complete then
            members[key] = nil
            changed = true
            gone(m, wasRaid or isRaid)
            V3.Fire("GROUP_MATE_LEFT", m, wasRaid or isRaid)
        else
            m.unit = nil
        end
    end
    local joined = {}
    for key, f in pairs(found) do
        if not members[key] then
            f.since = now
            members[key] = f
            for i = #former, 1, -1 do if former[i].key == key then table.remove(former, i) end end
            joined[#joined + 1] = f
        end
    end
    table.sort(joined, function(a, b) return a.key < b.key end)
    for _, m in ipairs(joined) do V3.Fire("GROUP_JOINED", m, initial) end
    if changed or #joined > 0 then V3.Changed("GROUP_CHANGED") end
end

function Group.Look() V3.Batch(look) end

V3.WhenAwake(function()
    started = GetTime()
    V3.OnGame("GROUP_ROSTER_UPDATE", Group.Look)
    V3.OnGame("PLAYER_ENTERING_WORLD", Group.Look)
    local function again() if not complete then Group.Look() end end
    V3.OnGame("PLAYER_REGEN_ENABLED", again)
    V3.OnGame("UNIT_NAME_UPDATE", again)
    Group.Look()
end)
