local _, V3 = ...
local Names, Classes, Reasons, Blacklist, History = V3.Names, V3.Classes, V3.Reasons, V3.Blacklist, V3.History

local function shown(entry) return Names.Display(entry.name, entry.realm, Classes.Hex(entry.class)) end
local function reason(entry)
    local text = Reasons.Text(entry.reason)
    return text and text ~= "" and text or "-"
end

local commands = {}

function V3.AddCommand(name, fn) commands[name] = fn end

function commands.add(args)
    local L = V3.L
    local name, rest = Names.SplitArg(args)
    if not name then return false end
    local entry, err = Blacklist.Add({ name = name, reason = rest })
    if not entry then V3.Print(L["could not add:"] .. " " .. L[err]) end
end

function commands.remove(args)
    local L = V3.L
    local name = Names.SplitArg(args)
    if not name then return false end
    local ok, err = Blacklist.Remove(name)
    if not ok then V3.Print(L["could not remove:"] .. " " .. L[err]) end
end

function commands.check(args)
    local L = V3.L
    local name = Names.SplitArg(args)
    if not name then return false end
    local entry = Blacklist.Get(name)
    if not entry then V3.Print(L["not on the list:"] .. " " .. name) return end
    V3.Print(shown(entry) .. " - " .. L["reason: %s (zone: %s)"]:format(reason(entry), entry.zone and entry.zone ~= "" and entry.zone or "-"))
end

function commands.list()
    local L = V3.L
    local keys = {}
    for key in pairs(Blacklist.All()) do keys[#keys + 1] = key end
    if #keys == 0 then V3.Print(L["blacklist is empty"]) return end
    table.sort(keys)
    V3.Print(L["%d entries:"]:format(#keys))
    for i = 1, math.min(#keys, 50) do
        local entry = Blacklist.Find(keys[i])
        DEFAULT_CHAT_FRAME:AddMessage("  " .. shown(entry) .. " - " .. reason(entry))
    end
end

function commands.undo()
    local L = V3.L
    local record = History.Manual()[1]
    if not record then V3.Print(L["Nothing to restore."]) return end
    local entry, err = History.Restore(record)
    if entry then V3.Print(L["Restored: %s"]:format(shown(entry)))
    elseif err == "already blacklisted" then V3.Print(L["%s is already on your blacklist."]:format(shown(record.entry))) end
end

local targetVerbs = {}

function V3.AddTargetCommand(verb, fn) targetVerbs[verb] = fn end
function V3.TargetVerbs()
    local t = {}
    for verb in pairs(targetVerbs) do t[#t + 1] = verb end
    table.sort(t)
    return t
end

local function target()
    local key, name, realm = Names.UnitKey("target")
    if not key or key == Names.UnitKey("player") then return nil end
    return { key = key, name = name, realm = realm, class = Classes.OfUnit("target") }
end

targetVerbs.add = function(who, args)

    if Blacklist.Find(who.key) then return V3.EditPlayer(who.key) end
    local entry, err = Blacklist.Add({ name = who.name, realm = who.realm, class = who.class, reason = args ~= "" and args or nil })
    if not entry then V3.Print(V3.L["could not add:"] .. " " .. V3.L[err]) end
end

targetVerbs.remove = function(who)
    local L = V3.L
    if not Blacklist.Find(who.key) then V3.Print(L["not on the list:"] .. " " .. Names.Display(who.name, who.realm)) return end
    local ok, err = Blacklist.RemoveKey(who.key)
    if not ok then V3.Print(L["could not remove:"] .. " " .. L[err]) end
end

function commands.target(args)
    local verb, rest = args:match("^(%S*)%s*(.-)$")
    local fn = targetVerbs[verb:lower()]
    if not fn then
        V3.Print(V3.L["usage:"] .. " /nbk target " .. table.concat(V3.TargetVerbs(), " | ") .. " (add [reason])")
        return
    end
    local who = target()
    if not who then V3.Print(V3.L["Target a player first."]) return end
    fn(who, rest)
end

function commands.settings() V3.OpenSettings() end
commands.config = commands.settings

function commands.set(args)
    local S = V3.Settings
    local id, value = args:match("^(%S+)%s*(.-)$")
    if not id or V3.DEFAULTS[id] == nil then V3.Print("no such setting: " .. (id or "-")) return end
    local kind = type(V3.DEFAULTS[id])
    if value == "reset" then S.Reset(id)
    elseif value ~= "" then
        local v
        if kind == "boolean" and (value == "true" or value == "false") then v = value == "true"
        elseif kind == "number" then v = tonumber(value)
        elseif kind == "string" then v = value end
        if v == nil then V3.Print(id .. ": " .. kind .. " expected") return end
        S.Set(id, v)
    end
    V3.Print(id .. " = " .. tostring(S.Get(id)) .. (S.IsChanged(id) and "" or " (default)"))
end

function commands.streamer()
    local S, L = V3.Settings, V3.L
    S.Set("look.streamer", not S.Get("look.streamer"))
    V3.Print(S.Get("look.streamer") and L["Streamer mode on: names show their first letter only, notes are hidden."] or L["Streamer mode off."])
end

function commands.warn()
    local list = {}
    for key, entry in pairs(Blacklist.All()) do
        if #list < 8 then list[#list + 1] = { key = key, entry = entry } end
    end
    if #list == 0 then V3.Print("the blacklist is empty") return end
    V3.Fire("GROUP_WARNING", list, true)
end

function commands.requests()
    for _, kind in ipairs(V3.Requests.KINDS) do
        V3.Print(("%s: %s, %s"):format(kind.event, kind.listens and "ready" or "not on this client", V3.Settings.Get(kind.setting) and "on" or "off"))
    end
    local log, blocked = V3.Requests.Log()
    for _, e in ipairs(log) do V3.Print(("%s %s %s -> %s"):format(e.at, e.event, e.who, e.result)) end
    V3.Print(("%d in the log, %d refused by the game"):format(#log, blocked))
end

function commands.report()
    local L, D = V3.L, V3.Diagnose
    V3.UI:CopyText({ title = L["Report for a bug"], text = D.Text(),
        hint = D.HasNames() and "Development build: the last parts have names of players. Ctrl+C copies it." or L["No names of players in it. Ctrl+C copies it, Esc closes."] })
end

function commands.export()
    local E = V3.Exchange
    local start = debugprofilestop()
    local text, n = E.Export()
    local parsed = E.Parse(text)
    local same = parsed and #parsed.entries == n and parsed.skipped == 0
    if same then
        local c = E.Classify(parsed)
        same = c.new == 0
    end
    V3.Print(("export: %d players, %d characters, %s, %d ms"):format(n, #text, same and "all read back" or "NOT all read back", debugprofilestop() - start))
end

function commands.search(args)
    local start = debugprofilestop()
    local found = V3.Search.List(Blacklist.All(), args)
    local ms = debugprofilestop() - start
    for i = 1, math.min(#found, 10) do V3.Print(shown(found[i].entry) .. " - " .. reason(found[i].entry)) end
    V3.Print(("%d found, %d ms"):format(#found, ms))
end

function commands.status()
    local why = { newer = "asleep: data from a newer version", convert = "asleep: conversion failed" }
    V3.Print(("%s, %s, %s"):format(V3.version, V3.flavor, V3.asleep and why[V3.asleep] or "awake"))
    if V3.db then
        local run = History.Run()
        V3.Print(("data %d, %d entries, %d put aside, history %d + %d"):format(V3.db.version, Blacklist.Count(), #V3.db.broken,
            #History.Manual(), run and #run.items or 0))
        local G = V3.Group
        V3.Print(("group: %s, %d others"):format(G.IsRaid() and "raid" or G.InGroup() and "party" or "none", #G.Members()))
        local I = V3.Ignore
        V3.Print(("ignore list %d / %d, %s%s"):format(I.Count(), I.CAP, I.IsReady() and "delivered: " .. I.ReadyHow() or "not delivered yet", I.IsFull() and ", full" or ""))
    elseif V3.Database.err then
        V3.Print(V3.Database.err)
    end
end

commands.rm, commands.delete = commands.remove, commands.remove

local ASLEEP = { status = true, report = true }

SLASH_NBK1 = "/nbk"
SlashCmdList["NBK"] = function(msg)
    local name, args = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    name = name:lower()
    local fn = commands[name]
    if name == "" then fn = function() V3.Main:Toggle() end end
    if V3.asleep and not ASLEEP[name] then fn = commands.status end
    if not fn or fn(args) == false then
        V3.Print(V3.L["usage:"] .. " /nbk | add <name[-realm]> [reason] | remove <name> | check <name> | target add|remove | list | undo | streamer | settings | report")
    end
end
