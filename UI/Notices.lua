local _, V3 = ...
local Names, Classes, Reasons = V3.Names, V3.Classes, V3.Reasons

local told = {}
local function once(what)
    if told[what] then return false end
    told[what] = true
    return true
end
local function shown(entry) return Names.Display(entry.name, entry.realm, Classes.Hex(entry.class)) end

V3.On("LISTED_WHISPER", function(key, entry)
    if not V3.Settings.Get("mute.whisperHint") or not once("whisper " .. key) then return end
    local L = V3.L
    local reason = entry.reason and entry.reason ~= "" and Reasons.Text(entry.reason) or L["no reason logged"]
    V3.Print(L["whisper from blacklisted %s (%s)"]:format(shown(entry), reason))
end)

local TEXT = {
    trade = "Trade with %s declined (blacklist, muted).",
    party = "Group invite from %s declined (blacklist, muted).",
    duel = "Duel request from %s declined (blacklist, muted).",
    petDuel = "Pet battle duel from %s declined (blacklist, muted).",
    guild = "Guild invite from %s declined (blacklist, muted).",
    guildList = "Invite into the guild <%s> declined (guild on your blacklist).",
}
V3.On("REQUEST_DECLINED", function(kind, key, entry)
    if not once(kind .. " " .. key) then return end
    local what = kind == "guildList" and V3.Guilds.Text(entry) or shown(entry)
    V3.Print(V3.L[TEXT[kind]]:format(what))
end)
