local V3 = _G.NBK
if not V3 then return end
local Names, Exchange, Group, S = V3.Names, V3.Exchange, V3.Group, V3.Settings

local Sync = {}
V3.Sync = Sync

local PREFIX, PROTO = "NBK", "1"
local MAX, CHUNK = 240, 200
local BN_MAX, BN_CHUNK = 4000, 3800
local BN_SEP = "\n"
local TIMEOUT = 60
Sync.WIRE = { remember = "rememberme" }

local function debug(...)
    if S.Get("sync.debug") then V3.Print("|cff888c99[Sync]|r " .. table.concat({ ... }, " ")) end
end

local OVERHEAD = 40
local LANES = {
    chat = { name = "chat", interval = 0.18, cps = 800, lock = true },
    bn = { name = "bn", interval = 1 / 3, cps = 3600 },
}
local function pace(l, msg) return math.max(l.interval, (#msg + OVERHEAD) / l.cps) end

function Sync.Seconds(messages, bytes, bn)
    local l = bn and LANES.bn or LANES.chat
    local s = math.max(messages * l.interval, ((bytes or 0) + messages * OVERHEAD) / l.cps)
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

for _, l in pairs(LANES) do l.queue, l.busy, l.paused, l.round = {}, false, false, 0 end
local told = false
local pump

function Sync.Queued()
    local n = 0
    for _, l in pairs(LANES) do
        for _, s in ipairs(l.queue) do n = n + #s.msgs - s.at + 1 end
    end
    return n
end

function Sync.Paused() return LANES.chat.paused or LANES.bn.paused end

local function resume(l)
    if not l.paused or (l.lock and Lock.Outgoing()) then return end
    l.paused = false
    debug("resumed", l.name, Sync.Queued())
    if not l.busy then l.busy = true; pump(l) end
end
function Sync.Resume() resume(LANES.chat); resume(LANES.bn) end

local function pause(l)
    l.busy = false
    if l.paused then return end
    l.paused, l.round = true, l.round + 1
    local mine = l.round
    local function look()
        if not l.paused or l.round ~= mine then return end
        resume(l)
        if l.paused then C_Timer.After(RESUME, look) end
    end
    C_Timer.After(RESUME, look)
    debug("paused", l.name, Sync.Queued())

    if not told then told = true; V3.Fire("SYNC_PAUSED") end
end

local function bnSender()
    local C = C_BattleNet
    if C and type(C.SendGameData) == "function" then return C.SendGameData end
    if type(BNSendGameData) == "function" then return BNSendGameData end
end

local function transmit(s, msg)
    if s.lane == LANES.bn then
        local fn = bnSender()
        if not fn then return "failed" end
        return outcome(pcall(fn, s.target, PREFIX, msg))
    end
    return outcome(pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, s.channel, s.target))
end

pump = function(l)
    local queue = l.queue
    local s = queue[1]
    if not s then l.busy = false; return end
    if l.lock and Lock.Outgoing() then return pause(l) end
    if s.at > 1 and GetTime() - s.last >= RESTART then s.at = 1; debug("restart", s.kind, s.name or s.channel) end
    local msg = s.msgs[s.at]
    local what = transmit(s, msg)
    if what == "sent" then
        s.at, s.tries, s.last, told = s.at + 1, 0, GetTime(), false
        if s.at > #s.msgs then table.remove(queue, 1) end
        if not queue[1] then l.busy = false; return end
        return C_Timer.After(pace(l, msg), l.next)
    elseif what == "locked" then
        return pause(l)
    elseif what == "again" and s.tries < TRIES then
        s.tries = s.tries + 1
        return C_Timer.After(RETRY, l.next)
    end

    table.remove(queue, 1)
    debug("dropped", what, s.kind, s.channel, s.name or "")
    if what == "offline" and (s.kind == "O" or s.kind == "G") then V3.Fire("SYNC_OFFLINE", s.name) end
    if not queue[1] then l.busy = false; return end
    return C_Timer.After(0, l.next)
end
for _, l in pairs(LANES) do l.next = function() pump(l) end end

V3.On("CHAT_LOCK", function(locked) if not locked then Sync.Resume() end end)

local function sid() return ("%08x"):format(math.random(0, 0x7FFFFFFF)) end
local function join(...) return table.concat({ ... }, "|") end

local function pack(msgs)
    local out, cur, size = {}, {}, 0
    for _, msg in ipairs(msgs) do
        if #cur > 0 and size + #BN_SEP + #msg > BN_MAX then
            out[#out + 1] = table.concat(cur, BN_SEP)
            cur, size = {}, 0
        end
        size = size + (#cur > 0 and #BN_SEP or 0) + #msg
        cur[#cur + 1] = msg
    end
    if #cur > 0 then out[#out + 1] = table.concat(cur, BN_SEP) end
    return out
end

local function enqueue(kind, channel, target, msgs, bn)
    if bn then msgs = pack(msgs) end
    local b = 0
    for _, msg in ipairs(msgs) do b = b + #msg end
    local l = bn and LANES.bn or LANES.chat
    l.queue[#l.queue + 1] = { kind = kind, lane = l, channel = bn and "BN" or channel, target = bn and bn.id or target,
        name = bn and bn.name or target, msgs = msgs, at = 1, tries = 0, last = GetTime() }
    if not l.busy and not l.paused then l.busy = true; pump(l) end
    return #msgs, b, bn ~= nil
end

local function session(kind, channel, target, list, lines, bn)
    local id, msgs, b = sid(), {}, 0
    local max, chunk = MAX, CHUNK
    if bn then max, chunk = BN_MAX, BN_CHUNK end
    local function out(msg) msgs[#msgs + 1] = msg end
    out(join(PROTO, kind, id, #lines, V3.version or "0", list))
    for i, line in ipairs(lines) do
        local msg = join(PROTO, "E", id, i, line)
        if #msg <= max then
            out(msg)
        else
            local parts = math.ceil(#line / chunk)
            for p = 1, parts do out(join(PROTO, "C", id, i, p, parts, line:sub((p - 1) * chunk + 1, p * chunk))) end
        end
    end
    out(join(PROTO, "F", id, #lines))
    debug(kind, id, list, #lines, bn and "BN" or channel, bn and bn.name or target or "")
    return enqueue(kind, channel, target, msgs, bn)
end

local function valid(channel, target)
    if channel == "WHISPER" then return target ~= nil and target ~= "", "missing target" end
    if channel == "FRIENDS" then return #Sync.FriendsOnline() > 0, "no friends online" end
    if channel == "GUILD" then return IsInGuild() and true or false, "not in a guild" end
    if channel == "PARTY" or channel == "RAID" then return IsInGroup() and true or false, "not in a group" end
    return false, "unsupported channel"
end

function Sync.Target(name, realm)
    local _, n, r = Names.Key(name, realm)
    if not n or r == "" or Names.Lower(r) == Names.Lower(Names.OwnRealm()) then return n end
    return n .. "-" .. r
end

local function keyOf(name) return (Names.Key(Names.FromUnitName(name))) end

local function bnAccounts()
    local t, C = {}, C_BattleNet
    if not S.Get("sync.bnet") or not bnSender() or not (BNGetNumFriends and C and C.GetFriendAccountInfo) then return t end
    if BNConnected and not BNConnected() then return t end
    local mine = UnitGUID and UnitGUID("player")
    local region = GetCurrentRegion and GetCurrentRegion()
    local function take(g)
        if type(g) ~= "table" or not g.isOnline or g.wowProjectID ~= WOW_PROJECT_ID or not g.gameAccountID then return end
        if type(g.characterName) ~= "string" or (g.clientProgram and g.clientProgram ~= (BNET_CLIENT_WOW or "WoW")) then return end
        if (mine and g.playerGuid == mine) or (region and g.regionID and g.regionID ~= region) then return end
        local key = (Names.Key(g.characterName, g.realmName))
        if key then t[key] = { id = g.gameAccountID, name = Sync.Target(g.characterName, g.realmName) } end
    end
    pcall(function()
        for i = 1, BNGetNumFriends() or 0 do
            local n = C.GetFriendNumGameAccounts and C.GetFriendNumGameAccounts(i) or 0
            if n > 0 and C.GetFriendGameAccountInfo then
                for j = 1, n do take(C.GetFriendGameAccountInfo(i, j)) end
            else
                local info = C.GetFriendAccountInfo(i)
                take(info and info.gameAccountInfo)
            end
        end
    end)
    return t
end
Sync.BattleNetFriends = bnAccounts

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
    local kind = Exchange.Get(wire).newOnly and "G" or "O"
    if channel == "FRIENDS" then

        local to, chat, bnet = Sync.FriendsOnline(), 0, 0
        for _, x in ipairs(to) do
            local s = Sync.Seconds(session(kind, "WHISPER", x.name, wire, t, x.bn))
            if x.bn then bnet = bnet + s else chat = chat + s end
        end
        return true, #t, held, math.max(chat, bnet), nil, #to
    end

    local bn = channel == "WHISPER" and bnAccounts()[keyOf(target)] or nil
    return true, #t, held, Sync.Seconds(session(kind, channel, target, wire, t, bn)), bn and "bn" or nil
end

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

function Sync.FriendsOnline()
    local bn, all = bnAccounts(), friends(true)
    for key, b in pairs(bn) do all[key] = all[key] or b.name end
    local t = {}
    for key, name in pairs(all) do t[#t + 1] = { name = name, bn = bn[key] } end
    table.sort(t, function(a, b) return a.name < b.name end)
    return t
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

local SCAN_WAIT = 10
local WAYS = { GUILD = true, PARTY = true, RAID = true, BN = true }
local scan = { found = {} }

function Sync.ScanReady() return not scan.at or GetTime() - scan.at >= SCAN_WAIT end

function Sync.ScanFound()
    local t = {}
    for _, x in pairs(scan.found) do t[#t + 1] = x end
    table.sort(t, function(a, b) return Names.Lower(a.name) < Names.Lower(b.name) end)
    return t
end

function Sync.Scan()
    if not S.Get("sync.enabled") then return nil, "sync disabled" end
    if not Sync.ScanReady() then return nil, "too soon" end
    scan.id, scan.at, scan.found = sid(), GetTime(), {}
    local msg, n = join(PROTO, "Q", scan.id, V3.version or "0"), 0
    if IsInGuild() then enqueue("Q", "GUILD", nil, { msg }); n = n + 1 end
    if IsInGroup() then enqueue("Q", IsInRaid() and "RAID" or "PARTY", nil, { msg }); n = n + 1 end
    for _, b in pairs(bnAccounts()) do enqueue("Q", "WHISPER", b.name, { msg }, b); n = n + 1 end
    debug("scan", scan.id, n)
    return n
end

local asked = {}
local function answer(sender, channel, id, bnId)
    if not WAYS[channel] then return debug("scan: not over", channel, sender) end
    if not S.Get("sync.enabled") or not S.Get("sync.visible") then return debug("scan: not visible", sender) end
    local key = keyOf(sender)
    if not key then return end
    local a = asked[key]
    if a and a.id ~= id and GetTime() - a.at < SCAN_WAIT / 2 then return end
    if a and a.id == id and a.ways[channel] then return end
    if not a or a.id ~= id then a = { id = id, at = GetTime(), ways = {} }; asked[key] = a end
    a.ways[channel] = true
    local msg = join(PROTO, "A", id, V3.version or "0", channel)
    enqueue("A", "WHISPER", sender, { msg }, channel == "BN" and { id = bnId, name = sender } or nil)
end

local function found(sender, id, rest)
    if not scan.id or id ~= scan.id then return end
    local key = keyOf(sender)
    if not key then return end
    local version, way = rest:match("^([^|]*)|?(.*)$")
    local x = scan.found[key] or { name = sender, ways = {} }
    x.version = version and version ~= "" and version:gsub("%c", ""):sub(1, 24) or "?"
    if WAYS[way] then x.ways[way] = true end
    scan.found[key] = x
    V3.Fire("SYNC_FOUND", key, x)
end

function Sync.Push(key)
    local entry = V3.Blacklist.Find(key)
    if not entry or entry.shareable == false or not S.Get("sync.enabled") then return 0 end
    local t = lines("blacklist", { key })
    if not t or #t ~= 1 then return 0 end
    local to, n = S.Get("sync.autoTo"), 0
    if to == "guild" then
        if IsInGuild() then session("P", "GUILD", nil, "blacklist", t); n = 1 end
    elseif to == "friends" then
        for _, x in ipairs(Sync.FriendsOnline()) do session("P", "WHISPER", x.name, "blacklist", t, x.bn); n = n + 1 end
    else

        local bn = bnAccounts()
        for _, name in ipairs(S.Get("sync.autoWho")) do
            if type(name) == "string" and name:find("%S") then
                name = name:match("^%s*(.-)%s*$")
                session("P", "WHISPER", name, "blacklist", t, bn[keyOf(name)]); n = n + 1
            end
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

local function receive(message, channel, sender, bnId)
    local v, kind, id, rest = message:match("^([^|]+)|([^|]+)|([^|]+)|?(.*)$")
    if v ~= PROTO then return debug("other protocol", sender) end

    local test = channel == "BN" and Sync.selfTest
    if keyOf(sender) == Names.UnitKey("player") and not test then return end

    if kind == "Q" then return answer(sender, channel, id, bnId) end
    if kind == "A" then return found(sender, id, rest) end
    local ok, why = Sync.Allowed(sender, channel)
    if not ok and not test then return debug("dropped", kind, sender, channel, why) end
    id = sender .. "\031" .. id
    local s = inbox[id]
    if kind == "O" or kind == "P" or kind == "G" then
        local total, _, list = rest:match("^([^|]*)|([^|]*)|?(.*)$")
        inbox[id] = { sender = sender, kind = kind, total = math.min(tonumber(total) or 0, 5000), list = list ~= "" and list or "blacklist",
            lines = {}, parts = {}, last = GetTime() }
        watch(id)
        if kind ~= "P" then
            local s2, bytes = inbox[id], inbox[id].total * Sync.ENTRY_BYTES
            local seconds = channel == "BN" and Sync.Seconds(math.ceil(bytes / BN_MAX) + 1, bytes, true)
                or Sync.Seconds(s2.total + 2, bytes)
            V3.Fire("SYNC_COMING", sender, s2.list, s2.total, seconds)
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

local function bnName(id)
    local C = C_BattleNet
    if not (C and C.GetGameAccountInfoByID) then return nil end
    local ok, g = pcall(C.GetGameAccountInfoByID, id)
    if not ok or type(g) ~= "table" or g.wowProjectID ~= WOW_PROJECT_ID or type(g.characterName) ~= "string" then return nil end
    return Sync.Target(g.characterName, g.realmName)
end

V3.OnGame("BN_CHAT_MSG_ADDON", function(prefix, text, _, senderID)
    if prefix ~= PREFIX or type(text) ~= "string" or not S.Get("sync.bnet") then return end
    local sender = bnName(senderID)
    if not sender then return debug("bn: unknown or another game", tostring(senderID)) end
    for msg in (text .. BN_SEP):gmatch("(.-)" .. BN_SEP) do
        if msg ~= "" then receive(msg, "BN", sender, senderID) end
    end
end)
