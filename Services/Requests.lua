local ADDON, V3 = ...
local Names, Blacklist = V3.Names, V3.Blacklist

local Requests = {}
V3.Requests = Requests

local OWN = 10
local ownKey, ownAt

local function asked(unit)
    ownKey, ownAt = Names.UnitKey(unit), GetTime()
end
local function isOwn(key)
    local own = ownKey == key and GetTime() - ownAt <= OWN
    if own then ownKey = nil end
    return own
end

local function popup(which) return function() StaticPopup_Hide(which) end end

local function given(name) return Names.FromUnitName(name) end
local function hasCancelDuel() return CancelDuel ~= nil end
local function cancelDuel() CancelDuel() end
Requests.KINDS = {
    { id = "trade", setting = "requests.trade", event = "TRADE_SHOW", unit = "NPC",
        who = function() return Names.Unit("NPC") end, isOwn = isOwn,
        canDecline = function() return CancelTrade ~= nil end, decline = function() CancelTrade() end },
    { id = "party", setting = "requests.party", event = "PARTY_INVITE_REQUEST", who = given,
        canDecline = function() return DeclineGroup ~= nil end, decline = function() DeclineGroup() end,
        hide = function()
            popup("PARTY_INVITE")()

            StaticPopupSpecial_Hide(LFGInvitePopup)
        end },
    { id = "duel", setting = "requests.duel", event = "DUEL_REQUESTED", who = given,
        canDecline = hasCancelDuel, decline = cancelDuel, hide = popup("DUEL_REQUESTED") },

    { id = "duel", setting = "requests.duel", event = "DUEL_TO_THE_DEATH_REQUESTED", who = given,
        canDecline = hasCancelDuel, decline = cancelDuel, hide = popup("DUEL_TO_THE_DEATH_REQUESTED") },
    { id = "petDuel", setting = "requests.duel", event = "PET_BATTLE_PVP_DUEL_REQUESTED", who = given,
        canDecline = function() return C_PetBattles ~= nil and C_PetBattles.CancelPVPDuel ~= nil end,
        decline = function() C_PetBattles.CancelPVPDuel() end, hide = popup("PET_BATTLE_PVP_DUEL_REQUESTED") },

    { id = "guild", setting = "requests.guild", event = "GUILD_INVITE_REQUEST", who = given,
        guild = function(_, guildName) return guildName end,
        canDecline = function() return DeclineGuild ~= nil end, decline = function() DeclineGuild() end,
        hide = function()
            popup("GUILD_INVITE")()
            GuildInviteFrame:Hide()
        end },
}

function Requests.CanDecline(setting)
    for _, kind in ipairs(Requests.KINDS) do
        if kind.setting == setting and kind.canDecline() then return true end
    end
    return false
end

local MAX = 8
local log, blocked = {}, 0

function Requests.Log() return log, blocked end

local function note(kind, who, result)
    table.insert(log, 1, { at = date("%H:%M:%S"), event = kind.event, who = who, result = result })
    log[MAX + 1] = nil
end

local function decline(kind, name)
    local ok, err = pcall(kind.decline)
    note(kind, name, ok and "declined" or tostring(err))
    if not ok then V3.Error(err); return false end
    if kind.hide then

        pcall(kind.hide)
        C_Timer.After(0, function() pcall(kind.hide) end)
    end
    return true
end

local function listedGuild(kind, name, realm, ...)
    if not kind.guild or not V3.Settings.Get("guilds.decline") then return false end
    local g, gkey = V3.Guilds.Get(kind.guild(...), realm)
    if not g then return false end
    if not decline(kind, name) then return true end
    V3.Guilds.Seen(gkey)
    V3.Fire("REQUEST_DECLINED", "guildList", gkey, g)
    return true
end

local function handle(kind, ...)
    local rawName, rawRealm = kind.who(...)
    local key, name, realm = Names.Key(rawName, rawRealm)
    if not key then note(kind, "?", Names.IsSecret(rawName) and "secret" or "unknown"); return end
    local own = kind.isOwn and kind.isOwn(key)
    local entry = Blacklist.Find(key)
    if not entry or entry.mute == false then
        if listedGuild(kind, name, realm, ...) then return end
        note(kind, name, "not muted"); return
    end
    if not V3.Settings.Get(kind.setting) then note(kind, name, "off"); return end
    if own then note(kind, name, "own"); return end

    if not decline(kind, name) then return end
    Blacklist.Seen(name, realm, kind.unit)
    V3.Fire("REQUEST_DECLINED", kind.id, key, entry)
end

V3.WhenAwake(function()
    for _, kind in ipairs(Requests.KINDS) do
        if kind.canDecline() then kind.listens = V3.OnGame(kind.event, function(...) handle(kind, ...) end) end
    end
    if hooksecurefunc then
        for _, fn in ipairs({ "InitiateTrade", "DropItemOnUnit" }) do
            if _G[fn] then hooksecurefunc(fn, asked) end
        end
    end
    local function refused(addon)
        if not Names.IsSecret(addon) and addon == ADDON then blocked = blocked + 1 end
    end
    V3.OnGame("ADDON_ACTION_BLOCKED", refused)
    V3.OnGame("ADDON_ACTION_FORBIDDEN", refused)
end)
