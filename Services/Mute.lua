local _, V3 = ...
local Names, Blacklist = V3.Names, V3.Blacklist

local Mute = {}
V3.Mute = Mute

Mute.EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL",
}

local KEEP = 200
local seen, ring, at = {}, {}, 0

local function first(id)
    if seen[id] then return false end
    at = at % KEEP + 1
    if ring[at] then seen[ring[at]] = nil end
    ring[at], seen[id] = id, true
    return true
end

local function readable(v) return not Names.IsSecret(v) and type(v) == "string" end

local function lineID(key, event, text, line)
    if not Names.IsSecret(line) and type(line) == "number" and line > 0 then return line end
    return ("%s|%s|%s|%s"):format(key, event, readable(text) and text or "", GetTime())
end

local function look(event, text, sender, ...)
    local key = Names.Key(sender)
    local entry = Blacklist.Find(key)
    if not entry then return false end
    local channel, _, line = select(7, ...)
    local hide = entry.mute ~= false and V3.Settings.Get("mute.hide")
    if not hide and event ~= "CHAT_MSG_WHISPER" then return false end
    if first(lineID(key, event, text, line)) then
        if not hide then
            Blacklist.Seen(entry.name, entry.realm)
            V3.Fire("LISTED_WHISPER", key, entry)
        elseif readable(text) then
            V3.Fire("MESSAGE_HIDDEN", { key = key, entry = entry, event = event, text = text,
                channel = readable(channel) and channel or nil, line = line })
        end
    end
    return hide
end

function Mute.Filter(_, event, ...)
    local ok, hide = pcall(look, event, ...)
    if not ok then V3.Error(hide); return false end
    return hide
end

local MARKED = {}
for _, e in ipairs(Mute.EVENTS) do MARKED[e] = true end
Mute.BL = "|cffd9534f[BL]|r "

local function mark(event, shown, _, sender)
    if not readable(event) or not MARKED[event] or not readable(shown) or shown == "" then return nil end
    if not V3.Settings.Get("mute.mark") then return nil end
    local key = Names.Key(sender)
    if not key then return nil end
    if Blacklist.Find(key) then return Mute.BL .. shown end
    local R = V3.Remember
    if R and R.Mark and V3.Settings.Get("remember.enabled") and R.Find(key) then return R.Mark() .. " " .. shown end
    return nil
end

function Mute.Mark(...)
    local ok, v = pcall(mark, ...)
    if not ok then V3.Error(v); return nil end
    return v
end

function Mute.CanMark()
    local U = ChatFrameUtil
    return type(U) == "table" and type(U.AddSenderNameFilter) == "function"
end

V3.WhenAwake(function()
    V3.ChatLock.Filter(Mute.EVENTS, Mute.Filter)
    V3.ChatLock.SenderFilter(Mute.Mark)
end)
