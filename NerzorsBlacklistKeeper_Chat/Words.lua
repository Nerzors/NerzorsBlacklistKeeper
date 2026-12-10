local V3 = _G.NBK
if not V3 then return end
local Names, S = V3.Names, V3.Settings

local Words = {}
V3.Words = Words

local EVENTS = {
    CHAT_MSG_SAY = "SAY", CHAT_MSG_YELL = "YELL", CHAT_MSG_EMOTE = "EMOTE", CHAT_MSG_TEXT_EMOTE = "EMOTE",
    CHAT_MSG_PARTY = "PARTY", CHAT_MSG_PARTY_LEADER = "PARTY_LEADER",
    CHAT_MSG_RAID = "RAID", CHAT_MSG_RAID_LEADER = "RAID_LEADER", CHAT_MSG_RAID_WARNING = "RAID_WARNING",
    CHAT_MSG_INSTANCE_CHAT = "INSTANCE", CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_LEADER",
    CHAT_MSG_GUILD = "GUILD", CHAT_MSG_OFFICER = "OFFICER",
    CHAT_MSG_WHISPER = "WHISPER", CHAT_MSG_CHANNEL = "CHANNEL",
}
Words.EVENTS = EVENTS
Words.CHANNELS = { "SAY", "YELL", "EMOTE", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING",
    "INSTANCE", "INSTANCE_LEADER", "GUILD", "OFFICER", "WHISPER", "CHANNEL" }

local LETTER = "%w_\128-\255"
local compiled, spared

local function trim(s) return type(s) == "string" and s:match("^%s*(.-)%s*$") or "" end
local function fold(s) return S.Get("words.case") and s or Names.Lower(s) end

local function compile()
    compiled, spared = {}, { full = {}, short = {} }
    local whole = S.Get("words.whole")
    for _, w in ipairs(S.Get("words.list") or {}) do
        w = trim(w)
        if w ~= "" then
            local p = fold(w):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
            if whole then p = "%f[" .. LETTER .. "]" .. p .. "%f[^" .. LETTER .. "]" end
            compiled[#compiled + 1] = { pattern = p, len = #w }
        end
    end

    table.sort(compiled, function(a, b) return a.len > b.len end)

    for _, name in ipairs(S.Get("words.whitelist") or {}) do
        name = Names.Lower(trim(name))
        if name:find("-", 1, true) then spared.full[(name:gsub("%s+", ""))] = true
        elseif name ~= "" then spared.short[name] = true end
    end
end
V3.On("SETTING_CHANGED", function(id) if id:find("^words%.") then compiled = nil end end)

function Words.Spared(sender)
    if type(sender) ~= "string" or sender == "" then return false end
    if not compiled then compile() end
    local key = Names.Key(sender)
    if key and key == Names.Key(Names.PlayerFull()) then return true end
    local low = Names.Lower(sender)
    if spared.full[low] or spared.short[low:match("^([^%-]+)") or low] then return true end

    if not low:find("-", 1, true) and spared.full[low .. "-" .. Names.Lower(Names.OwnRealm() or "")] then return true end
    local R = V3.Remember
    return R ~= nil and S.Get("remember.enabled") == true and R.Find(key) ~= nil
end

local function stars(s) return ("*"):rep(#s:gsub("[\128-\191]", "")) end

function Words.Censor(text)
    if not compiled then compile() end
    local hay, hit = fold(text), false
    for _, w in ipairs(compiled) do
        local from = 1
        while true do
            local a, b = hay:find(w.pattern, from)
            if not a then break end
            if b < a then break end
            local mask = stars(text:sub(a, b))

            text = text:sub(1, a - 1) .. mask .. text:sub(b + 1)
            hay = hay:sub(1, a - 1) .. mask .. hay:sub(b + 1)
            from = a + #mask
            hit = true
        end
    end
    return text, hit
end

local function hits(text)
    if not compiled then compile() end
    local hay = fold(text)
    for _, w in ipairs(compiled) do
        if hay:find(w.pattern) then return true end
    end
    return false
end

function Words.Check(text, sender, channel)
    if not S.Get("words.enabled") or type(text) ~= "string" or text == "" then return nil end
    if not compiled then compile() end
    if #compiled == 0 or not channel or S.Get("words.channel." .. channel) == false then return nil end
    if not hits(text) then return nil end
    if Words.Spared(sender) then return nil, nil, true end
    if S.Get("words.mode") == "hide" then return "hide" end
    return "censor", (Words.Censor(text))
end

local NONE = {}
local function counters()
    local chat = V3.db and V3.db.chat
    if not chat then return NONE end
    if type(chat.counters) ~= "table" then chat.counters = {} end
    return chat.counters
end
function Words.Counters()
    local c = counters()
    return { censored = c.censored or 0, hidden = c.hidden or 0, spared = c.spared or 0 }
end
local function count(what)
    local c = counters()
    if c == NONE then return end
    c[what] = (c[what] or 0) + 1
    V3.Fire("WORDS_COUNTED")
end
function Words.ResetCounters()
    local c = counters()
    c.censored, c.hidden, c.spared = nil, nil, nil
    V3.Fire("WORDS_COUNTED")
end

local KEEP = 200
local answers, ring, at = {}, {}, 0

local function remember(id, answer)
    at = at % KEEP + 1
    if ring[at] then answers[ring[at]] = nil end
    ring[at], answers[id] = id, answer
end

local function readable(v) return type(v) == "string" and not Names.IsSecret(v) end

local function look(event, text, sender, ...)
    if not readable(text) or not readable(sender) then return false end
    local line = select(9, ...)
    local id = not Names.IsSecret(line) and type(line) == "number" and line > 0 and line or nil
    local answer = id and answers[id]
    if not answer then
        local what, censored, saved = Words.Check(text, sender, EVENTS[event])
        answer = { what = what, text = censored }
        if what == "hide" then count("hidden") elseif what == "censor" then count("censored") elseif saved then count("spared") end
        if id then remember(id, answer) end
    end
    if answer.what == "hide" then return true end
    if answer.what == "censor" then return false, answer.text, sender, ... end
    return false
end

local function pass(ok, ...)
    if not ok then V3.Error((...)); return false end
    return ...
end
function Words.Filter(_, event, ...) return pass(pcall(look, event, ...)) end

V3.WhenAwake(function() V3.ChatLock.Filter(EVENTS, Words.Filter) end)
