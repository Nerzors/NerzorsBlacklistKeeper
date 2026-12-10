local V3 = _G.NBK
if not V3 then return end
local Names, Exchange, Group, S = V3.Names, V3.Exchange, V3.Group, V3.Settings

local Sync = {}
V3.Sync = Sync

local PREFIX, PROTO = "NBK", "1"
local MAX, CHUNK = 240, 200
local TIMEOUT = 60
Sync.WIRE = { remember = "rememberme" }

local function debug(...)
    if S.Get("sync.debug") then V3.Print("|cff888c99[Sync]|r " .. table.concat({ ... }, " ")) end
end

local INTERVAL, CPS, OVERHEAD = 0.18, 800, 40
local function pace(msg) return math.max(INTERVAL, (#msg + OVERHEAD) / CPS) end

function Sync.Seconds(messages, bytes)
    local s = math.max(messages * INTERVAL, ((bytes or 0) + messages * OVERHEAD) / CPS)
    return math.ceil(s / 5) * 5
end

Sync.ENTRY_BYTES = 180

local Lock = V3.ChatLock
local RETRY, TRIES = 1, 10
local RESUME = 5
local RESTART = TIMEOUT - 15

local R = Enum and Enum.SendAddonMessageResult or {}
local SUCCESS, LOCKDOWN, OFFLINE = R.Success or 0, R.AddOnMessageLockdown or 11, R.TargetOffline or 12
local THROTTLED = { [R.AddonMessageThrottle or 3] = true, [R.ChannelThrottle or 8] = true }
if R.ChatThrottled then THROTTLED[R.ChatThrottled] = true end

local function outcome(ok, r)
    if not ok then return "failed" end
    if r == nil or r == true or r == SUCCESS then return "sent" end
    if r == false or THROTTLED[r] then return "again" end
    if r == LOCKDOWN then return "locked" end
    if r == OFFLINE then return "offline" end
    return "failed"
end

local queue, busy, paused, told, round = {}, false, false, false, 0
local pump

function Sync.Queued()
    local n = 0
    for _, s in ipairs(queue) do n = n + #s.msgs - s.at + 1 end
    return n
end

function Sync.Paused() return paused end

function Sync.Resume()
    if not paused or Lock.Outgoing() then return end
    paused = false
    debug("resumed", Sync.Queued())
    if not busy then busy = true; pump() end
end

local function pause()
    busy = false
    if paused then return end
    paused, round = true, round + 1
    local mine = round
    local function look()
        if not paused or round ~= mine then return end
        Sync.Resume()
        if paused then C_Timer.After(RESUME, look) end
    end
    C_Timer.After(RESUME, look)
    debug("paused", Sync.Queued())

    if not told then told = true; V3.Fire("SYNC_PAUSED") end
end

pump = function()
    local s = queue[1]
    if not s then busy = false; return end
    if Lock.Outgoing() then return pause() end
    if s.at > 1 and GetTime() - s.last >= RESTART then s.at = 1; debug("restart", s.kind, s.target or s.channel) end
    local msg = s.msgs[s.at]
    local what = outcome(pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, s.channel, s.target))
    if what == "sent" then
        s.at, s.tries, s.last, told = s.at + 1, 0, GetTime(), false
        if s.at > #s.msgs then table.remove(queue, 1) end
        if not queue[1] then busy = false; return end
        return C_Timer.After(pace(msg), pump)
    elseif what == "locked" then
        return pause()
    elseif what == "again" and s.tries < TRIES then
        s.tries = s.tries + 1
        return C_Timer.After(RETRY, pump)
    end

    table.remove(queue, 1)
    debug("dropped", what, s.kind, s.channel, s.target or "")
    if what == "offline" and s.kind == "O" then V3.Fire("SYNC_OFFLINE", s.target) end
    if not queue[1] then busy = false; return end
    return C_Timer.After(0, pump)
end

V3.On("CHAT_LOCK", function(locked) if not locked then Sync.Resume() end end)

local function sid() return ("%08x"):format(math.random(0, 0x7FFFFFFF)) end
local function join(...) return table.concat({ ... }, "|") end

local function session(kind, channel, target, list, lines)
    local id, msgs, b = sid(), {}, 0
    local function out(msg) msgs[#msgs + 1] = msg; b = b + #msg end
    out(join(PROTO, kind, id, #lines, V3.version or "0", list))
    for i, line in ipairs(lines) do
        local msg = join(PROTO, "E", id, i, line)
        if #msg <= MAX then
            out(msg)
        else
            local parts = math.ceil(#line / CHUNK)
            for p = 1, parts do out(join(PROTO, "C", id, i, p, parts, line:sub((p - 1) * CHUNK + 1, p * CHUNK))) end
        end
    end
    out(join(PROTO, "F", id, #lines))
    debug(kind, id, list, #lines, channel, target or "")
    queue[#queue + 1] = { kind = kind, channel = channel, target = target, msgs = msgs, at = 1, tries = 0, last = GetTime() }
    if not busy and not paused then busy = true; pump() end
    return #msgs, b
end

local function valid(channel, target)
    if channel == "WHISPER" then return target ~= nil and target ~= "", "missing target" end
    if channel == "GUILD" then return IsInGuild() and true or false, "not in a guild" end
    if channel == "PARTY" or channel == "RAID" then return IsInGroup() and true or false, "not in a group" end
    return false, "unsupported channel"
end

function Sync.Target(name, realm)
    local _, n, r = Names.Key(name, realm)
    if not n or r == "" or Names.Lower(r) == Names.Lower(Names.OwnRealm()) then return n end
    return n .. "-" .. r
end

local function lines(list, keys)
    local wire = Sync.WIRE[list] or list
    if not Exchange.Get(wire) then return nil, "unknown list" end
    local only
    if keys then only = {}; for _, key in ipairs(keys) do only[key] = true end end
    local t, held = Exchange.Lines({ list = wire, keys = only, sharedOnly = true })
    return t, held, wire
end

function Sync.Share(channel, target, list, keys)
    if not S.Get("sync.enabled") then return nil, "sync disabled" end
    local ok, why = valid(channel, target)
    if not ok then return nil, why end
    local t, held, wire = lines(list or "blacklist", keys)
    if not t then return nil, held end
    if #t == 0 then return nil, held > 0 and "only private entries" or "list is empty" end
    return true, #t, held, Sync.Seconds(session("O", channel, target, wire, t))
end

local function keyOf(name) return (Names.Key(Names.FromUnitName(name))) end

local function inGuild(key)
    if not IsInGuild() or not GetNumGuildMembers then return false end
    for i = 1, GetNumGuildMembers() or 0 do
        local name = GetGuildRosterInfo(i)
        if type(name) == "string" and keyOf(name) == key then return true end
    end
    return false
end

local function friends(online)
    local t = {}
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        for i = 1, BNGetNumFriends() or 0 do
            local info = C_BattleNet.GetFriendAccountInfo(i)
            local game = info and info.gameAccountInfo
            if game and type(game.characterName) == "string" and game.wowProjectID == WOW_PROJECT_ID and (game.isOnline or not online) then
                local key = (Names.Key(game.characterName, game.realmName))
                if key then t[key] = Sync.Target(game.characterName, game.realmName) end
            end
        end
    end
    if C_FriendList and C_FriendList.GetNumFriends then
        for i = 1, C_FriendList.GetNumFriends() or 0 do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and type(info.name) == "string" and (info.connected or not online) then
                local key = keyOf(info.name)
                if key then t[key] = info.name end
            end
        end
    end
    return t
end

function Sync.Reachable(who)
    return friends()[who.key] ~= nil or inGuild(who.key) or Group.Find(who.key) ~= nil
end

function Sync.Allowed(sender, channel)
    if not S.Get("sync.enabled") then return false, "sync disabled" end
    local from, key = S.Get("sync.from"), keyOf(sender)
    if from == "none" or not key then return false, "from nobody" end
    if from == "anyone" then return true, "anyone" end
    local mate = inGuild(key)
    if mate and (channel == "GUILD" or from == "guild" or from == "friends") then return true, "guild" end
    if from == "friends" and friends()[key] then return true, "friend" end
    return false, "not trusted"
end

function Sync.Push(key)
    local entry = V3.Blacklist.Find(key)
    if not entry or entry.shareable == false or not S.Get("sync.enabled") then return 0 end
    local t = lines("blacklist", { key })
    if not t or #t ~= 1 then return 0 end
    local to, n = S.Get("sync.autoTo"), 0
    local function whisper(name) session("P", "WHISPER", name, "blacklist", t); n = n + 1 end
    if to == "guild" then
        if IsInGuild() then session("P", "GUILD", nil, "blacklist", t); n = 1 end
    elseif to == "friends" then
        local names = {}
        for _, name in pairs(friends(true)) do names[#names + 1] = name end
        table.sort(names)
        for _, name in ipairs(names) do whisper(name) end
    else
        for _, name in ipairs(S.Get("sync.autoWho")) do
            if type(name) == "string" and name:find("%S") then whisper(name:match("^%s*(.-)%s*$")) end
        end
    end
    return n
end

local OWN = { user = true, list = true, ignoreList = true }
V3.On("BLACKLIST_ADDED", function(key, _, why)
    if not OWN[why] or not S.Get("sync.auto") then return end
    C_Timer.After(0, function() Sync.Push(key) end)
end)

local inbox, pending = {}, nil

function Sync.Pending() return pending end

local function watch(id)
    C_Timer.After(TIMEOUT, function()
        local s = inbox[id]
        if not s then return end
        if GetTime() - s.last >= TIMEOUT then inbox[id] = nil else watch(id) end
    end)
end

local function finish(id)
    local s = inbox[id]
    inbox[id] = nil
    local lines = {}
    for i = 1, s.total do if s.lines[i] then lines[#lines + 1] = s.lines[i] end end
    if #lines == 0 then return debug("empty", s.sender) end
    local text = "!NBK1!|" .. s.list .. "\n" .. table.concat(lines, "\n")
    if s.kind == "P" then
        local parsed = Exchange.Parse(text)
        local e = parsed and parsed.entries[1]
        if not e then return debug("push not readable", s.sender) end
        if Exchange.Get(parsed.list).has(e.key) then return debug("push known", s.sender, e.key) end
        return V3.Fire("SYNC_PUSHED", s.sender, parsed.list, e.entry, e.key)
    end
    pending = { sender = s.sender, list = s.list, text = text, count = #lines }
    V3.Fire("SYNC_RECEIVED", s.sender, s.list, text, #lines)
end

local function receive(message, channel, sender)
    local v, kind, id, rest = message:match("^([^|]+)|([^|]+)|([^|]+)|?(.*)$")
    if v ~= PROTO then return debug("other protocol", sender) end
    if keyOf(sender) == Names.UnitKey("player") then return end
    local ok, why = Sync.Allowed(sender, channel)
    if not ok then return debug("dropped", kind, sender, channel, why) end
    id = sender .. "\031" .. id
    local s = inbox[id]
    if kind == "O" or kind == "P" then
        local total, _, list = rest:match("^([^|]*)|([^|]*)|?(.*)$")
        inbox[id] = { sender = sender, kind = kind, total = math.min(tonumber(total) or 0, 5000), list = list ~= "" and list or "blacklist",
            lines = {}, parts = {}, last = GetTime() }
        watch(id)
        if kind == "O" then
            local s2 = inbox[id]
            V3.Fire("SYNC_COMING", sender, s2.list, s2.total, Sync.Seconds(s2.total + 2, s2.total * Sync.ENTRY_BYTES))
        end
    elseif not s then
        return
    end
    if s then s.last = GetTime() end
    if kind == "E" then
        local i, line = rest:match("^(%d+)|(.*)$")
        i = tonumber(i)
        if i and i <= s.total and line ~= "" then s.lines[i] = line end
    elseif kind == "C" then
        local i, part, parts, data = rest:match("^(%d+)|(%d+)|(%d+)|(.*)$")
        i, part, parts = tonumber(i), tonumber(part), tonumber(parts)
        if not i or i > s.total or not part or not parts or part > parts or parts > 100 then return end
        local buf = s.parts[i] or { have = 0, data = {} }
        s.parts[i] = buf
        if not buf.data[part] then buf.data[part], buf.have = data, buf.have + 1 end
        if buf.have == parts then s.lines[i], s.parts[i] = table.concat(buf.data, "", 1, parts), nil end
    elseif kind == "F" then
        finish(id)
    end
end

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
V3.OnGame("CHAT_MSG_ADDON", function(prefix, message, channel, sender)
    if prefix ~= PREFIX or type(message) ~= "string" or type(sender) ~= "string" then return end
    receive(message, channel, sender)
end)
