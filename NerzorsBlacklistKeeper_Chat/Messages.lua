local V3 = _G.NBK
if not V3 then return end
local Names, S = V3.Names, V3.Settings

local Messages = {}
V3.Messages = Messages

local MAX, DAY = 500, 86400
Messages.MAX = MAX

local CHANNEL = {
    CHAT_MSG_SAY = "SAY", CHAT_MSG_YELL = "YELL", CHAT_MSG_EMOTE = "EMOTE", CHAT_MSG_TEXT_EMOTE = "EMOTE",
    CHAT_MSG_PARTY = "PARTY", CHAT_MSG_PARTY_LEADER = "PARTY",
    CHAT_MSG_RAID = "RAID", CHAT_MSG_RAID_LEADER = "RAID", CHAT_MSG_RAID_WARNING = "RAID",
    CHAT_MSG_INSTANCE_CHAT = "INSTANCE", CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE",
    CHAT_MSG_GUILD = "GUILD", CHAT_MSG_OFFICER = "OFFICER",
    CHAT_MSG_WHISPER = "WHISPER", CHAT_MSG_CHANNEL = "CHANNEL", CHAT_MSG_COMMUNITIES_CHANNEL = "COMMUNITY",
}
local TEXT = { SAY = "Say", YELL = "Yell", EMOTE = "Emote", PARTY = "Party", RAID = "Raid", INSTANCE = "Instance",
    GUILD = "Guild", OFFICER = "Officer", WHISPER = "Whisper", CHANNEL = "Channel", COMMUNITY = "Community" }

local function db()
    if type(NBKChatDB) ~= "table" then NBKChatDB = {} end
    local d = NBKChatDB
    d.version = d.version or 1
    if type(d.players) ~= "table" then d.players = {} end
    return d
end
local function players() return db().players end

local function sound(p)
    if type(p) ~= "table" or type(p.name) ~= "string" or type(p.list) ~= "table" then return false end
    for i = #p.list, 1, -1 do
        local m = p.list[i]
        if type(m) ~= "table" or type(m.text) ~= "string" or type(m.at) ~= "number" then table.remove(p.list, i) end
    end
    return #p.list > 0
end

function Messages.All() return players() end
function Messages.Find(key) return key and players()[key] or nil end
function Messages.Count()
    local n = 0
    for _ in pairs(players()) do n = n + 1 end
    return n
end
function Messages.Total()
    local n = 0
    for _, p in pairs(players()) do n = n + #p.list end
    return n
end

function Messages.ChannelText(m)
    if m.channel == "CHANNEL" and m.name and m.name ~= "" then return m.name end
    return V3.L[TEXT[m.channel] or "Channel"]
end

local function channelName(s)
    if type(s) ~= "string" or Names.IsSecret(s) then return nil end
    s = s:gsub("^%d+%.%s*", ""):gsub("%s+%-.*$", "")
    return s ~= "" and s or nil
end

function Messages.Keep(info)
    if not S.Get("messages.enabled") or type(info.text) ~= "string" or info.text == "" then return end
    local e, all = info.entry, players()
    local p = all[info.key]
    if not p then
        p = { list = {} }
        all[info.key] = p
    end
    p.name, p.realm, p.class = e.name, e.realm, e.class or p.class
    local list = p.list
    list[#list + 1] = { at = time(), channel = CHANNEL[info.event] or "CHANNEL", name = channelName(info.channel), text = info.text }
    while #list > MAX do table.remove(list, 1) end
    V3.Changed("MESSAGES_CHANGED")
end
V3.On("MESSAGE_HIDDEN", function(info) Messages.Keep(info) end)

function Messages.Remove(keys)
    local gone, all = {}, players()
    for _, key in ipairs(keys) do
        if all[key] then
            gone[#gone + 1] = { key = key, player = all[key] }
            all[key] = nil
        end
    end
    if #gone > 0 then V3.Changed("MESSAGES_CHANGED") end
    return gone
end

function Messages.Put(gone)
    local all = players()
    for _, item in ipairs(gone) do all[item.key] = item.player end
    V3.Changed("MESSAGES_CHANGED")
end

function Messages.Clear()
    local n, d = Messages.Total(), db()
    d.players = {}
    V3.Changed("MESSAGES_CHANGED")
    return n
end

function Messages.Prune()
    local days, all, changed = S.Get("messages.days"), players(), false
    local limit = (tonumber(days) or 0) > 0 and time() - days * DAY or nil
    for key, p in pairs(all) do
        if sound(p) and limit then
            local list, keep = p.list, {}
            for _, m in ipairs(list) do if m.at >= limit then keep[#keep + 1] = m end end
            if #keep < #list then p.list, changed = keep, true end
        end
        if not sound(p) then all[key], changed = nil, true end
    end
    if changed then V3.Changed("MESSAGES_CHANGED") end
end

V3.WhenAwake(function() Messages.Prune() end)
V3.On("SETTING_CHANGED", function(id) if id == "messages.days" then Messages.Prune() end end)
V3.Classes.AddSource(function(key) local p = Messages.Find(key); return p and p.class end)
