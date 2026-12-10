local ADDON, V3 = ...
_G.NBK = V3

V3.name = ADDON

V3.NBK2 = "NerzorsBlacklistKeeper"

local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
V3.version = getMeta and getMeta(ADDON, "Version") or "?"

local FLAVORS = {
    [WOW_PROJECT_MAINLINE or 1] = "retail",
    [WOW_PROJECT_CLASSIC or 2] = "era",
    [WOW_PROJECT_MISTS_CLASSIC or 19] = "mop",
    [WOW_PROJECT_CAMELOT or 18] = "forever",
}
V3.flavor = FLAVORS[WOW_PROJECT_ID] or "unknown"

function V3.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe2b04aNBK|r " .. msg)
end

function V3.IsAddOnLoaded(name)
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return (isLoaded and isLoaded(name)) and true or false
end

local whenOpen = {}
function V3.WhenOpen(fn) whenOpen[#whenOpen + 1] = fn end

local whenAwake = {}
function V3.WhenAwake(fn) whenAwake[#whenAwake + 1] = fn end

local atLogin = {}
function V3.AtLogin(fn) atLogin[#atLogin + 1] = fn end

V3.ready, V3.asleep = false, false

local function why(state)
    local L = V3.L
    if state == "newer" then return L["Your data was saved by a newer version. Nothing was changed; please update NBK."] end
    return L["Your data could not be converted. Nothing was changed; please report this."]
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")

        V3.dbState = V3.Database.Open()
        for _, fn in ipairs(whenOpen) do fn() end
        return
    end
    self:UnregisterEvent("PLAYER_LOGIN")
    if V3.dbState ~= "ok" then
        V3.asleep = V3.dbState
        V3.Print(why(V3.asleep))
    end
    V3.ready = true
    if V3.dbState == "ok" then
        for _, fn in ipairs(atLogin) do fn() end
    end
    if not V3.asleep then
        for _, fn in ipairs(whenAwake) do fn() end
    end
end)
