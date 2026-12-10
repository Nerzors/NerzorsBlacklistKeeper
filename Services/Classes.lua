local _, V3 = ...
local Names = V3.Names

local Classes = {}
V3.Classes = Classes

Classes.COLORS = {
    WARRIOR     = { 0.78, 0.61, 0.43 },
    PALADIN     = { 0.96, 0.55, 0.73 },
    HUNTER      = { 0.67, 0.83, 0.45 },
    ROGUE       = { 1.00, 0.96, 0.41 },
    PRIEST      = { 1.00, 1.00, 1.00 },
    SHAMAN      = { 0.00, 0.44, 0.87 },
    MAGE        = { 0.25, 0.78, 0.92 },
    WARLOCK     = { 0.53, 0.53, 0.93 },
    MONK        = { 0.00, 1.00, 0.59 },
    DRUID       = { 1.00, 0.49, 0.04 },
    DEMONHUNTER = { 0.64, 0.19, 0.79 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    EVOKER      = { 0.20, 0.58, 0.50 },
}

local HEX = {}
for class, c in pairs(Classes.COLORS) do
    HEX[class] = ("%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

function Classes.Hex(class) return class and HEX[class] or "ffffff" end
function Classes.RGB(class)
    local c = class and Classes.COLORS[class]
    if c then return c[1], c[2], c[3] end
    return 1, 1, 1
end

function Classes.OfUnit(unit)
    if not unit or not UnitExists(unit) then return nil end
    local _, class = UnitClass(unit)
    if Names.IsSecret(class) or type(class) ~= "string" then return nil end
    return class
end
local ofUnit = Classes.OfUnit

local UNITS = { "target", "focus", "mouseover" }
for i = 1, 4 do UNITS[#UNITS + 1] = "party" .. i end
for i = 1, 40 do UNITS[#UNITS + 1] = "raid" .. i end

local function nearby(key)
    for _, unit in ipairs(UNITS) do
        if Names.UnitKey(unit) == key then
            local class = ofUnit(unit)
            if class then return class end
        end
    end
end

local function guild(key)
    if not IsInGuild or not IsInGuild() or not GetNumGuildMembers or not GetGuildRosterInfo then return nil end
    for i = 1, GetNumGuildMembers() or 0 do
        local full, _, _, _, _, _, _, _, _, _, class = GetGuildRosterInfo(i)
        if class and Names.Key(full) == key then return class end
    end
end

local function known(class) return not Names.IsSecret(class) and type(class) == "string" and Classes.COLORS[class] ~= nil end

local function who(key)
    local F = C_FriendList
    if not F or not F.GetNumWhoResults or not F.GetWhoInfo then return nil end
    for i = 1, F.GetNumWhoResults() or 0 do
        local info = F.GetWhoInfo(i)

        if type(info) == "table" and Names.Key(info.fullName) == key and known(info.filename) then return info.filename end
    end
end

local HEARD = 200
local heard, order = {}, {}
function Classes.Heard(key, class)
    if not key or not known(class) then return end
    if not heard[key] then
        order[#order + 1] = key
        if #order > HEARD then heard[table.remove(order, 1)] = nil end
    end
    heard[key] = class
end
local function fromChat(_, sender, _, _, _, _, _, _, _, _, _, guid)
    if Names.IsSecret(sender) or Names.IsSecret(guid) or type(sender) ~= "string" or type(guid) ~= "string" or not GetPlayerInfoByGUID then return end
    local _, class = GetPlayerInfoByGUID(guid)
    Classes.Heard(Names.Key(sender), class)
end
V3.WhenAwake(function()
    for _, event in ipairs(V3.Mute.EVENTS) do
        V3.OnGame(event, function(...)
            local ok, err = pcall(fromChat, ...)
            if not ok then V3.Error(err) end
        end)
    end
end)

local sources = {}
function Classes.AddSource(fn) sources[#sources + 1] = fn end

function Classes.Find(key, unit)
    local ok, class = pcall(ofUnit, unit)
    if ok and class then return class end
    if not key then return nil end
    for _, fn in ipairs({ nearby, guild, function(k) return heard[k] end, who }) do
        ok, class = pcall(fn, key)
        if ok and class then return class end
    end
    for _, fn in ipairs(sources) do
        ok, class = pcall(fn, key)
        if ok and class then return class end
    end
end
