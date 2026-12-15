local _, V3 = ...
local Names, Classes, Reasons, Blacklist = V3.Names, V3.Classes, V3.Reasons, V3.Blacklist

local UnitTooltip = {}
V3.UnitTooltip = UnitTooltip

local sources = {}
function UnitTooltip.Add(order, fn)
    sources[#sources + 1] = { order = order, fn = fn }
    table.sort(sources, function(a, b) return a.order < b.order end)
end

local function show(tooltip, unit)
    if InCombatLockdown() then return end
    local key = Names.UnitKey(unit)
    if not key then return end
    for _, s in ipairs(sources) do
        local ok, added = pcall(s.fn, tooltip, key, unit)
        if not ok then V3.Error(added) end
        if ok and added then tooltip:Show() return end
    end
end

local function ofMouse(guid)
    local mouse = UnitGUID("mouseover")
    return Names.IsSecret(guid) or Names.IsSecret(mouse) or guid == nil or guid == mouse
end

V3.WhenAwake(function()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
            if tooltip == GameTooltip and ofMouse(data and data.guid) then show(tooltip, "mouseover") end
        end)
    else
        GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip)
            local _, unit = tooltip:GetUnit()
            show(tooltip, unit)
        end)
    end
end)

local BRAND, RED, DIM, MUTE, WHITE = "|cff9b59b6NBK|r ", "|cffff6666%s|r", "|cff888c99%s|r", "|cffff9955%s|r", "|cffffffff%s|r"
local function on(id) return V3.Settings.Get("tooltip." .. id) end
local function filled(s) return s ~= nil and s ~= "" end

UnitTooltip.Add(10, function(tooltip, key, unit)
    if not on("enabled") then return end
    local entry = Blacklist.Find(key)
    if not entry then return end
    if not entry.class then
        local class = Classes.OfUnit(unit)
        if class then Blacklist.Update(key, { class = class }) end
    end
    local L = V3.L
    local function line(color, label, value, r, g, b) tooltip:AddLine(color:format(label .. ":") .. " " .. value, r, g, b, true) end

    tooltip:AddLine(" ")
    tooltip:AddDoubleLine(BRAND .. RED:format(L["Blacklisted"]), DIM:format(V3.FormatDate(entry.addedAt)), 1, 1, 1, 1, 1, 1)
    if on("reason") then
        local reason = filled(entry.reason) and Reasons.Text(entry.reason) or DIM:format(L["no reason logged"])
        line(WHITE, L["Reason"], reason, 1, 0.85, 0.85)
    end
    if on("notes") and filled(entry.notes) then line(DIM, L["Notes"], V3.Names.Note(entry.notes), 0.8, 0.8, 0.85) end
    if on("zone") and filled(entry.zone) then line(DIM, L["Added in"], entry.zone, 0.75, 0.75, 0.8) end
    local count = entry.encounterCount or 0
    if on("encounters") and count > 0 then
        local last = DIM:format("(" .. L["last %s"]:format(V3.FormatDate(entry.lastSeen)) .. ")")
        line(DIM, L["Encounters"], count .. " " .. last, 0.75, 0.75, 0.8)
    end
    if on("mute") and entry.mute ~= false then tooltip:AddLine(MUTE:format(L["Chat muted"])) end
    if on("pin") and entry.pinned then tooltip:AddLine(DIM:format(L["Pinned"])) end
    return true
end)

UnitTooltip.Add(30, function(tooltip, _, unit)
    if not V3.Settings.Get("guilds.tooltip") then return end
    local g, gkey = V3.Guilds.ForUnit(unit)
    if not g then return end
    local L = V3.L
    V3.Guilds.Seen(gkey)
    tooltip:AddLine(" ")
    tooltip:AddDoubleLine(BRAND .. RED:format(L["Guild on your blacklist"]), DIM:format("<" .. V3.Guilds.Text(g) .. ">"), 1, 1, 1, 1, 1, 1)
    local reason = filled(g.reason) and Reasons.Text(g.reason) or DIM:format(L["no reason logged"])
    tooltip:AddLine(WHITE:format(L["Reason"] .. ":") .. " " .. reason, 1, 0.85, 0.85, true)
    if filled(g.notes) then tooltip:AddLine(DIM:format(L["Notes"] .. ":") .. " " .. V3.Names.Note(g.notes), 0.8, 0.8, 0.85, true) end
    return true
end)
