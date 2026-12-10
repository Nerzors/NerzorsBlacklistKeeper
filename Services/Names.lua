local _, V3 = ...

local Names = {}
V3.Names = Names

function Names.IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end
local secret = Names.IsSecret

local function forever() return V3.flavor == "forever" end

local LOWER = {}
do
    local function utf(c) return string.char(192 + math.floor(c / 64), 128 + c % 64) end
    local function pair(upper, lower) LOWER[utf(upper)] = utf(lower) end
    for c = 0xC0, 0xDE do if c ~= 0xD7 then pair(c, c + 0x20) end end
    for c = 0x100, 0x136, 2 do if c ~= 0x130 then pair(c, c + 1) end end
    for c = 0x139, 0x147, 2 do pair(c, c + 1) end
    for c = 0x14A, 0x176, 2 do pair(c, c + 1) end
    pair(0x178, 0xFF)
    for c = 0x179, 0x17D, 2 do pair(c, c + 1) end
    for c = 0x391, 0x3A9 do if c ~= 0x3A2 then pair(c, c + 0x20) end end
    for c = 0x400, 0x40F do pair(c, c + 0x50) end
    for c = 0x410, 0x42F do pair(c, c + 0x20) end
end

function Names.Lower(s)
    return (s:lower():gsub("[\195-\223][\128-\191]", LOWER))
end

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")) end

local function cleanRealm(s) return (s:gsub("[%s%-]+", "")) end

function Names.OwnRealm()
    if forever() then return "" end
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or ""
    return cleanRealm(realm)
end

function Names.Key(name, realm)
    if secret(name) or secret(realm) or type(name) ~= "string" then return nil end
    if type(realm) ~= "string" or realm == "" then
        local n, r = name:match("^(.-)%-(.+)$")
        if n then name, realm = n, r else realm = nil end
    end
    name = trim((name:gsub("%-$", "")))
    if name == "" then return nil end
    if forever() then return Names.Lower(name) .. "-", name, "" end
    realm = realm and cleanRealm(realm) or ""
    if realm == "" then realm = Names.OwnRealm() end
    return Names.Lower(name) .. "-" .. Names.Lower(realm), name, realm
end

function Names.Unit(unit)
    local name, second = UnitName(unit)
    if not forever() or secret(name) or secret(second) or not name then return name, second end
    if type(second) == "string" and second ~= "" then return name .. " " .. second, nil end
    return name, nil
end

function Names.UnitKey(unit)
    if not unit or not UnitExists(unit) or not UnitIsPlayer(unit) then return nil end
    local name, realm = Names.Unit(unit)
    return Names.Key(name, realm)
end

function Names.FromUnitName(name, realm)
    if not forever() or secret(name) or secret(realm) or type(name) ~= "string" then return name, realm end
    if realm == nil then
        local n, r = name:match("^(.-)%-(.+)$")
        if not n or n == "" then return name, realm end
        name, realm = n, r
    end
    if type(realm) ~= "string" or realm == "" or realm:find("%d") then return name, realm end
    return name .. " " .. realm, nil
end

function Names.Player() return (Names.Unit("player")) end
function Names.PlayerFull()
    local name = Names.Player()
    if type(name) ~= "string" then return nil end
    return name .. "-" .. Names.OwnRealm()
end

function Names.RealmSuffix(realm)
    if forever() or secret(realm) or type(realm) ~= "string" or realm == "" then return "" end
    return "-" .. realm
end

function Names.Display(name, realm, hex)
    local shown = name or "?"
    if hex then shown = ("|cff%s%s|r"):format(hex, shown) end
    return shown .. Names.RealmSuffix(realm)
end

function Names.SplitArg(args)
    if type(args) ~= "string" then return nil, "" end
    local quoted, rest = args:match('^%s*"([^"]+)"%s*(.*)$')
    if quoted then return quoted, rest end
    local first, after = args:match("^%s*(%S+)%s*(.*)$")
    if not first then return nil, "" end
    if forever() and not first:find("-", 1, true) then
        local second, rest2 = after:match("^(%S+)%s*(.*)$")
        if second then return first .. " " .. second, rest2 end
    end
    return first, after
end

function Names.FormatRun(map, level)
    if type(map) ~= "string" or map == "" or type(level) ~= "number" or level <= 0 then return nil end
    return ("%s +%d"):format(map, level)
end

function Names.CurrentRun()
    local CM = C_ChallengeMode
    if V3.flavor ~= "retail" or type(CM) ~= "table" or type(CM.GetActiveChallengeMapID) ~= "function"
        or type(CM.GetActiveKeystoneInfo) ~= "function" or type(CM.GetMapUIInfo) ~= "function" then return nil end
    local ok, id = pcall(CM.GetActiveChallengeMapID)
    if not ok or secret(id) or type(id) ~= "number" or id == 0 then return nil end
    local okL, level = pcall(CM.GetActiveKeystoneInfo)
    if not okL or secret(level) then return nil end
    local okN, map = pcall(CM.GetMapUIInfo, id)
    if not okN or secret(map) then return nil end
    return Names.FormatRun(map, level)
end

function Names.Zone()
    local zone = Names.CurrentRun() or (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText())
    if secret(zone) or type(zone) ~= "string" then return "" end
    return zone
end
