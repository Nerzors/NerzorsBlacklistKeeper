local _, V3 = ...
local Names = V3.Names

local Diagnose = {}
V3.Diagnose = Diagnose

local sections = {}
function Diagnose.Add(order, title, fn, names)
    sections[#sections + 1] = { order = order, title = title, fn = fn, names = names }
    table.sort(sections, function(a, b) return a.order < b.order end)
end
function Diagnose.HasNames()
    for _, s in ipairs(sections) do if s.names then return true end end
    return false
end

function Diagnose.Show(v)
    if Names.IsSecret(v) then return "(secret)" end
    if type(v) == "table" then return "table(" .. #v .. ")" end
    return tostring(v)
end
function Diagnose.Quote(v)
    if not Names.IsSecret(v) and type(v) == "string" then return '"' .. v .. '"' end
    return Diagnose.Show(v)
end

function Diagnose.Try(line, label, fn, ...)
    if type(fn) ~= "function" then line(label .. ": (missing)") return end
    local function shown(ok, ...)
        if not ok then return "error " .. Diagnose.Show((...)) end
        local n, t = math.min(select("#", ...), 10), {}
        for i = 1, n do t[i] = Diagnose.Quote((select(i, ...))) end
        return n == 0 and "(nothing)" or table.concat(t, " ")
    end
    line(label .. ":", shown(pcall(fn, ...)))
end

function Diagnose.Text()
    local out = {}
    local function line(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = Diagnose.Show((select(i, ...))) end
        out[#out + 1] = table.concat(t, " ")
    end
    for _, s in ipairs(sections) do
        if #out > 0 then line("") end
        line("-- " .. s.title)
        local ok, err = pcall(s.fn, line, Diagnose.Quote)
        if not ok then line("error in this part:", err) end
    end

    return (table.concat(out, "\n"):gsub("|", "/"))
end

local function yes(v) return v and "yes" or "no" end

Diagnose.Add(10, "NBK", function(line, q)
    local version, build, _, toc = GetBuildInfo()
    line("version", V3.version, " client", V3.flavor, " build", version, build, " interface", toc, " project", WOW_PROJECT_ID)
    line("language of the client", q(GetLocale()), " of NBK", q(V3.Locale.Current()), " font", (V3.UI.font:match("[^\\]+$")), " ", date("%Y-%m-%d %H:%M"))
    line("state:", V3.asleep and "asleep: " .. V3.asleep or V3.ready and "awake" or "not logged in yet", " data:", V3.dbState, V3.Database.err or "")
    local w, h = GetPhysicalScreenSize()
    line(("screen %.0f x %.0f, UI scale %.4f, window scale %.2f, theme"):format(w, h, UIParent:GetEffectiveScale(), V3.UI.scale), q(V3.UI.theme))
end)

Diagnose.Add(20, "errors of NBK this session", function(line)
    local list = V3.Errors()
    for _, e in ipairs(list) do line(("%dx %s %s"):format(e.count, date("%H:%M:%S", e.at), e.text)) end
    if #list == 0 then line("(none)") end
end)

Diagnose.Add(30, "data", function(line)
    if not V3.db then line("(not open)") return end
    local n, muted, pinned, noClass, wrong, longest = 0, 0, 0, 0, 0, 0
    for key, e in pairs(V3.Blacklist.All()) do
        n = n + 1
        if e.mute ~= false then muted = muted + 1 end
        if e.pinned then pinned = pinned + 1 end
        if not e.class then noClass = noClass + 1 end
        if Names.Key(e.name, e.realm) ~= key then wrong = wrong + 1 end
        longest = math.max(longest, #(e.notes or ""))
    end
    line(("blacklist: %d, muted %d, pinned %d, without class %d, wrong key %d, longest note %d"):format(n, muted, pinned, noClass, wrong, longest))
    local run = V3.History.Run()
    line(("history: %d, last run %s"):format(#V3.History.Manual(), run and ("%s with %d"):format(run.source, #run.items) or "none"))
    local aside, parts = {}, {}
    for _, b in ipairs(V3.db.broken) do aside[b.section] = (aside[b.section] or 0) + 1 end
    for section, count in pairs(aside) do parts[#parts + 1] = section .. " " .. count end
    table.sort(parts)
    line("schema", V3.db.version, " put aside:", #parts > 0 and table.concat(parts, ", ") or "nothing")
end)

Diagnose.Add(40, "settings that are not the default", function(line)
    local ids = {}
    for id in pairs(V3.DEFAULTS) do if V3.Settings.IsChanged(id) then ids[#ids + 1] = id end end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local v = V3.Settings.Get(id)
        line(id, "=", type(v) == "table" and #v .. " in the list" or v)
    end
    if #ids == 0 then line("(none)") end
end)

Diagnose.Add(50, "ignore list", function(line)
    local I = V3.Ignore
    line(("%d of %d, %s, %s"):format(I.Count(), I.CAP, I.IsReady() and "delivered: " .. tostring(I.ReadyHow()) or "not delivered", I.IsFull() and "full" or "not full"))
    local c = I.Character()
    line("saved copy:", c and c.scannedAt and date("%Y-%m-%d %H:%M", c.scannedAt) or "none")
end)

Diagnose.Add(60, "group, requests, chat", function(line)
    local G = V3.Group
    line("group:", G.IsRaid() and "raid" or G.InGroup() and "party" or "none", " others known:", #G.Members(), " the game says:", IsInGroup(), IsInRaid(), GetNumGroupMembers())
    for _, kind in ipairs(V3.Requests.KINDS) do line(kind.event .. ":", kind.listens and "ready" or "not on this client") end
    local log, blocked = V3.Requests.Log()
    for _, e in ipairs(log) do line(" ", e.at, e.event, "->", e.result) end
    line("refused by the game:", blocked)
end)

Diagnose.Add(70, "what this client has", function(line)
    local has = {}
    for _, x in ipairs({ { "secret values", issecretvalue }, { "Menu.ModifyMenu", Menu and Menu.ModifyMenu }, { "TooltipDataProcessor", TooltipDataProcessor },
        { "ChatFrameUtil filters", ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter }, { "sender name filter", ChatFrameUtil and ChatFrameUtil.AddSenderNameFilter },{ "old chat filters", ChatFrame_AddMessageEventFilter }, { "C_FriendList", C_FriendList },
        { "C_ChallengeMode", C_ChallengeMode }, { "C_LFGList", C_LFGList }, { "C_BattleNet", C_BattleNet }, { "C_EncodingUtil", C_EncodingUtil }, { "EventRegistry", EventRegistry } }) do
        has[#has + 1] = x[1] .. " " .. yes(x[2])
    end
    line(table.concat(has, ", "))
    line("public API:", yes(LibStub("LibNBKApi-1.0", true)))
end)

if V3.flavor == "forever" then
    Diagnose.Add(76, "who list on Forever", function(line) V3.Who.Describe(line) end)
end

local KNOWN = { "!BugGrabber", "BugSack", "ElvUI", "EllesmereUI", "EllesmereUIGroupFinder", "totalRP3", "Plater", "Prat-3.0", "Chattynator", "Glass", "WIM", "ls_Glass", "PremadeGroupsFilter", "GlobalIgnoreList" }
Diagnose.Add(80, "addons", function(line, q)
    local C = C_AddOns or {}
    local num, info = C.GetNumAddOns or GetNumAddOns, C.GetAddOnInfo or GetAddOnInfo
    local loaded = 0

    local function state(name)
        local ok, v = pcall(C.GetAddOnEnableState, name, Names.Player())
        return ok and v or "?"
    end
    for i = 1, num and num() or 0 do
        local name, _, _, loadable, reason = info(i)
        if V3.IsAddOnLoaded(name) then loaded = loaded + 1 end
        if name:find("^NerzorsBlacklistKeeper") then line(name .. ":", V3.IsAddOnLoaded(name) and "loaded" or "not loaded", " loadable", loadable, " reason", q(reason), " enabled here", state(name)) end
    end
    local found = {}
    for _, name in ipairs(KNOWN) do if V3.IsAddOnLoaded(name) then found[#found + 1] = name end end
    line("loaded in all:", loaded, " of these:", #found > 0 and table.concat(found, ", ") or "none")
end)
