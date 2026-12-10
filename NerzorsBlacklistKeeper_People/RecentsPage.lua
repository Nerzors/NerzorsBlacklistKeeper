local V3 = _G.NBK
if not V3 then return end
local ui, Main, Actions, Blacklist, Recents, Remember, S = V3.UI, V3.Main, V3.Actions, V3.Blacklist, V3.Recents, V3.Remember, V3.Settings

local function on() return S.Get("recents.enabled") end
local function remembered(key) return S.Get("remember.enabled") and Remember.Find(key) ~= nil end
local function listed(key) return Blacklist.Find(key) ~= nil or remembered(key) end

local function remove(keys)
    local L, gone = V3.L, Recents.Remove(keys)
    Main:Say(#gone == 1 and L["Removed from recent groups: %s"]:format(Actions.Name(gone[1])) or L["Removed from recent groups: %d"]:format(#gone),
        function() Recents.Put(gone) end)
end

local function toBlacklist(keys)
    local L, added = V3.L, {}
    V3.Batch(function()
        for _, key in ipairs(keys) do

            local e = Recents.Find(key)
            if Blacklist.Add({ name = e.name, realm = e.realm, class = e.class, why = "list" }) then added[#added + 1] = key end
        end
    end)
    if #added == 0 then return end
    if #added == 1 then Main:Select(added[1]) end
    Main:Say(#added == 1 and L["added %s"]:format(Actions.Name(Blacklist.Find(added[1]))) or L["Added to the blacklist: %d"]:format(#added), function()
        V3.Batch(function()
            for _, key in ipairs(added) do Blacklist.RemoveKey(key, { why = "undo" }) end
        end)
    end)
end

local function clear()
    local L, n = V3.L, Recents.Count()
    if n == 0 then return ui:Confirm({ id = "recentsClear", title = L["Recent groups"], text = L["Recent groups are empty."], yes = false, no = L["OK"] }) end
    ui:Confirm({
        id = "recentsClear", title = L["Recent groups"], danger = true, yes = L["Clear"], no = L["Cancel"],
        text = n == 1 and L["Clear the one player of recent groups?"] or L["Clear the %d players of recent groups?"]:format(n),
        onYes = function() Recents.Clear() end,
    })
end

local SPEC = {
    key = "recents", title = "Recent groups",
    list = Recents.Map,
    sort = { "seen", true },
    columns = {
        { key = "name", text = "Name", width = 200, sort = "name", class = true, cell = function(e) return Actions.Name(e) end,
            icons = function(_, key)
                if Blacklist.Find(key) then return { { "nav-blacklist", V3.L["On your blacklist"], "danger" } } end
                if remembered(key) then return { { "star", V3.L["Remembered"], "star" } } end
                return {}
            end },
        { key = "count", text = "Encounters", width = 112, drop = 1, desc = true, sort = function(e) return e.count or 1 end, cell = function(e) return tostring(e.count or 1) end },
        { key = "seen", text = "Last", width = 104, desc = true, sort = function(e) return e.lastSeen or 0 end, cell = function(e) return V3.FormatDate(e.lastSeen) end },
        { key = "zone", text = "Zone", sort = "zone", cell = function(e) return e.zone and e.zone ~= "" and e.zone or "-" end },
    },
    filters = {
        { key = "all", text = "All" },
        { key = "new", text = "On no list", fn = function(_, key) return not listed(key) end },
        { key = "listed", text = "On the blacklist", fn = function(_, key) return Blacklist.Find(key) ~= nil end },
        { key = "remembered", text = "Remembered", fn = function(_, key) return remembered(key) end, show = function() return S.Get("remember.enabled") end },
    },
    rows = {
        { image = function() return "star" end, shown = function(e) return S.Get("remember.enabled") and not listed(V3.Names.Key(e.name, e.realm)) end,
            tip = function() return V3.L["Remember"] end,
            onClick = function(key, e)
                local entry = Remember.Add({ name = e.name, realm = e.realm, class = e.class })
                if entry then Main:Say(V3.L["Remembered: %s"]:format(Actions.Name(entry)), function() Remember.Remove({ key }) end) end
            end },
        { image = function() return "act-add" end, shown = function(e) return not Blacklist.Find(V3.Names.Key(e.name, e.realm)) end,
            tip = function() return V3.L["Add to blacklist"] end,
            onClick = function(key, e) V3.AddPlayer({ key = key, name = e.name, realm = e.realm, class = e.class }) end },
        { image = function() return "close" end, tip = function() return V3.L["Remove from recent groups"] end, onClick = function(key) remove({ key }) end },
    },
    bulk = function()
        local L = V3.L
        return { { L["Add to blacklist"], toBlacklist }, { L["Remove"], remove, true } }
    end,
    tail = function() return (" / %d"):format(S.Get("recents.max")) end,
    empty = { "nav-recents", "No group yet", "After your first group you see here who you played with. Raids don't count." },
}

local function make(parent)
    local view = V3.ListPage(parent, SPEC)
    for _, event in ipairs({ "RECENTS_CHANGED", "BLACKLIST_CHANGED", "REMEMBER_CHANGED" }) do V3.On(event, function() view:Dirty() end) end
    return view
end

Main.AddPage({ key = "recents", order = 40, name = "Recent groups", icon = "nav-recents", shown = on, count = Recents.Count, make = make })

V3.Options.AddGroup("people", { name = "Recent groups", options = {
    { type = "switch", set = "recents.enabled", name = "Remember who you grouped with", text = "Parties and dungeon groups, no raids. Switched off, the list stays." },
    { type = "select", set = "recents.scope", name = "Keep the list", text = "Switching keeps the other one for later.", dep = "recents.enabled",
        choices = { { "account", "For all characters" }, { "char", "Per character" } } },
    { type = "select", set = "recents.max", name = "At most", text = "Who was seen longest ago drops out first.", dep = "recents.enabled",
        choices = { { 10, "10" }, { 15, "15" }, { 25, "25" }, { 50, "50" } } },
    { type = "button", name = "Clear recent groups", text = "Asks first.", label = "Clear...", danger = true, run = clear },
} })

V3.Card.AddSection({
    key = "recents", order = 40, title = "Recent groups", pages = { "recents" },
    shown = function(who) return on() and Recents.Find(who.key) ~= nil end,
    listed = function(who) return Recents.Find(who.key) ~= nil end,
    summary = function(who) local e = Recents.Find(who.key); return e and V3.FormatDate(e.lastSeen) or nil end,
    link = function(who) return V3.L["Remove"], function() remove({ who.key }) end end,
    make = function(c) return { info = ui:Text(c, "", 12, "muted") } end,
    draw = function(p, at, who)
        local L, e = V3.L, Recents.Find(who.key)
        local text = (e.count or 1) == 1 and L["Grouped once, on %s."]:format(V3.FormatDate(e.lastSeen))
            or L["Grouped %d times, last on %s."]:format(e.count, V3.FormatDate(e.lastSeen))
        if e.zone and e.zone ~= "" then text = text .. " " .. L["In %s."]:format(e.zone) end
        at:Text(p.info, text, 4)
    end,
})

V3.Actions.AddMenu(80, function(add, key)
    if on() and Recents.Find(key) then add(V3.L["Remove from recent groups"], function() remove({ key }) end) end
end)
