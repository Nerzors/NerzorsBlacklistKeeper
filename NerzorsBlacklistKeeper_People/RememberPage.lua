local V3 = _G.NBK
if not V3 then return end
local ui, Main, Card, Actions, Names, Classes, Blacklist, History, Remember, Rate, S =
    V3.UI, V3.Main, V3.Card, V3.Actions, V3.Names, V3.Classes, V3.Blacklist, V3.History, V3.Remember, V3.Rate, V3.Settings

local function on() return S.Get("remember.enabled") end

local function unremember(key, record)
    Remember.Remove({ key })
    if record then History.Restore(record) end
end

local function said(entry, record)
    local L = V3.L
    local text = L["Remembered: %s"]:format(Actions.Name(entry))
    if record then text = text .. " " .. L["Taken off the blacklist."] end
    return text
end

local function remember(who)
    local entry, key, record = Remember.Add({ name = who.name, realm = who.realm, class = who.class })
    if not entry then return end
    Main:Select(key, entry)
    Main:Say(said(entry, record), function() unremember(key, record) end)
end

local function remove(keys)
    local L, gone = V3.L, Remember.Remove(keys)
    if #gone == 0 then return end
    Main:Say(#gone == 1 and L["No longer remembered: %s"]:format(Actions.Name(gone[1].entry)) or L["No longer remembered: %d"]:format(#gone),
        function() Remember.Put(gone) end)
end

local function clear()
    local L, n = V3.L, Remember.Count()
    if n == 0 then return ui:Confirm({ id = "rememberClear", title = L["Remember"], text = L["Nobody is remembered."], yes = false, no = L["OK"] }) end
    ui:Confirm({
        id = "rememberClear", title = L["Remember"], danger = true, yes = L["Clear"], no = L["Cancel"],
        text = n == 1 and L["Clear the one remembered player?"] or L["Clear all %d remembered players?"]:format(n),
        onYes = function() Remember.Clear() end,
    })
end

local function export(keys) V3.ExchangeWindow:Open("export", keys, "remember") end

local moved = {}
V3.On("REMEMBER_MOVED", function(_, entry, why)
    local L = V3.L
    if why == "import" or why == "sync" then return end
    if why == "user" then return V3.Print(L["No longer remembered: %s"]:format(Names.Display(entry.name, entry.realm, Classes.Hex(entry.class)))) end
    moved[#moved + 1] = entry
    if #moved > 1 then return end
    C_Timer.After(0, function()
        local list = moved
        moved = {}
        Main:Also(#list == 1 and L["No longer remembered: %s"]:format(Actions.Name(list[1])) or L["No longer remembered: %d"]:format(#list))
    end)
end)

local function filled(s) return s ~= nil and s ~= "" end

local SPEC = {
    key = "remember", title = "Remember",
    list = Remember.All,
    sort = { "date", true },
    columns = {
        { key = "name", text = "Name", width = 200, sort = "name", class = true, cell = function(e) return Actions.Name(e) end },
        { key = "rating", text = "Rating", width = 112, desc = true, sort = function(e) return e.rating or 0 end, cell = function() return "" end,
            icons = function(e)
                local L, t, n = V3.L, {}, e.rating or 0
                local tip = L[n == 1 and "1 star" or ("%d stars"):format(n)]
                for i = 1, 5 do t[i] = { i <= n and "star" or "star-empty", tip, i <= n and "star" or "muted" } end
                return t
            end },
        { key = "notes", text = "Notes", sort = function(e) return e.notes or "" end, cell = function(e) return filled(e.notes) and Names.Note(e.notes) or "-" end },
        { key = "run", text = "Run", width = 150, drop = 2, show = function() return V3.flavor == "retail" end,
            sort = function(e) return e.run or "" end, cell = function(e) return filled(e.run) and e.run or "-" end },
        { key = "date", text = "Added", width = 96, drop = 1, desc = true, sort = function(e) return e.addedAt or 0 end, cell = function(e) return V3.FormatDate(e.addedAt) end },
    },
    rows = {
        { image = function() return "close" end, tip = function() return V3.L["No longer remember"] end, onClick = function(key) remove({ key }) end },
    },
    bulk = function()
        local L = V3.L
        local t = { { L["Export"], export } }

        if V3.Sync then t[#t + 1] = { L["Share..."], function(keys) V3.Sync.Window("remember", keys) end } end
        t[#t + 1] = { L["Remove"], remove, true }
        return t
    end,
    buttons = {
        { text = function() return V3.L["Rate group"] end, onClick = function() Rate.Group() end, usable = Rate.CanGroup,
            tip = "Rate the players of your party: only in a party, not alone and not in a raid." },
    },
    empty = { "nav-remember", "Nobody remembered yet", "Good players you want to find again. Rate them after a group, or right-click a player.",
        "Remember a player", function() V3.AddPlayer({ to = "remember" }) end },
}

local function make(parent)
    local view = V3.ListPage(parent, SPEC)
    for _, event in ipairs({ "REMEMBER_CHANGED", "BLACKLIST_CHANGED" }) do V3.On(event, function() view:Dirty() end) end
    return view
end

Main.AddPage({ key = "remember", order = 30, name = "Remember", icon = "nav-remember", shown = on, count = Remember.Count, make = make })
V3.On("REMEMBER_CHANGED", function() Main:Later() end)

local stars = {}
for n = 1, 5 do stars[n] = { n, n == 1 and "1 star" or ("%d stars"):format(n) } end

V3.Options.AddGroup("people", { name = "Remember", options = {
    { type = "switch", set = "remember.enabled", name = "Remember good players", text = "With stars and a note. Switched off, the list stays." },
    { type = "switch", set = "remember.tooltip", name = "Show the rating in the tooltip", text = "The blacklist always comes first.", dep = "remember.enabled" },
    { type = "switch", set = "remember.askMplus", name = "Ask after Mythic+", text = "After a finished key: rate the group.", dep = "remember.enabled",
        shown = function() return V3.flavor == "retail" end, words = "m+ dungeon key" },
    { type = "switch", set = "remember.askLeave", name = "Ask when I leave a group", text = "Who was there for five minutes and is on no list. Not after a raid.", dep = "remember.enabled" },
    { type = "switch", set = "remember.askMateLeave", name = "Ask when someone leaves the group", text = "", dep = "remember.enabled" },
    { type = "switch", set = "remember.askInRaid", name = "Also in a raid", text = "", dep = "remember.askMateLeave" },
    { type = "select", set = "remember.rating", name = "Default rating", text = "Chosen for new players.", dep = "remember.enabled", choices = stars },
    { type = "button", name = "Export the list", text = "Import: in the same window.", label = "Export...", run = function() export() end },
    { type = "button", name = "Clear the list", text = "Asks first.", label = "Clear...", danger = true, run = clear },
} })

Card.AddStore("remember", {
    find = Remember.Find, update = Remember.Update,
    saved = function(e, field) return e[field] or "" end,
})
Card.AddFinder(Remember.Find)

local function info(e)
    local L = V3.L
    local t = filled(e.zone) and L["Added on %s in %s."]:format(V3.FormatDate(e.addedAt), e.zone) or L["Added on %s."]:format(V3.FormatDate(e.addedAt))
    if filled(e.run) then t = t .. " " .. L["Run: %s."]:format(e.run) end
    local former = Names.FormerShown(e.formerNames)
    if former ~= "" then t = t .. " " .. L["Formerly: %s."]:format(former) end
    return t
end

Card.AddSection({
    key = "remember", order = 20, title = "Remember", pages = { "remember" },
    shown = function() return on() end,
    listed = function(who) return Remember.Find(who.key) ~= nil end,
    summary = function(who)
        local e = Remember.Find(who.key)
        if not e then return nil end
        local n = Remember.Rating(e.rating)
        return V3.L[n == 1 and "1 star" or ("%d stars"):format(n)]
    end,

    badge = function(who) if Remember.Find(who.key) and not Blacklist.Find(who.key) then return V3.L["Remembered"], "ok" end end,
    link = function(who) if Remember.Find(who.key) then return V3.L["Remove"], function() remove({ who.key }) end end end,
    make = function(c)
        local L, p = V3.L, {}
        p.stars = ui:Stars(c, { size = 18, onRate = function(n) Card:Set("remember.rating", n) end })
        p.noteL = Card.Label(c, L["Notes"])
        p.note = Card.Notes(c, { field = "remember.notes", multi = true, max = 1000, height = 64 })
        p.info = ui:Text(c, "", 12, "muted"); p.info:SetWordWrap(true)
        p.add = ui:Button(c, { text = L["Remember"], onClick = function() remember(Card.who) end })
        return p
    end,
    draw = function(p, at, who)
        local e = Remember.Find(who.key)
        if not e then return at:Row({ p.add }) end
        at:Put(p.stars, 8, 18); p.stars:Set(Card:Get("remember.rating"))
        at:Put(p.noteL, 3, 14)
        p.note:PutAt(at, Card:Get("remember.notes"))
        at:Text(p.info, info(e), 4)
    end,
})

Card.AddKind({
    key = "remember", text = "Remember", shown = on,
    listed = function(key) return Blacklist.Find(key) or Remember.Find(key) end,
    make = function(c)
        local L, p = V3.L, {}
        p.ratingL = Card.Label(c, L["Rating"])
        p.stars = ui:Stars(c, { size = 18, onRate = function(n) Card:Set("rating", n) end })
        p.noteL = Card.Label(c, L["Notes"])
        p.note = Card.Input(c, { field = "notes", multi = true, max = 1000, height = 64 })
        return p
    end,
    draw = function(p, at, f)
        at:Put(p.ratingL, 3, 14)
        at:Put(p.stars, 10, 18); p.stars:Set(f.rating or S.Get("remember.rating"))
        at:Put(p.noteL, 3, 14)
        at:Put(p.note, 8); p.note:Fill(f.notes)
    end,
    save = function(f, who)
        local L, old = V3.L, Remember.Find(who.key)
        if old then return nil, L["%s is already remembered."]:format(Actions.Name(old)), who.key end
        local entry, key, record = Remember.Add({ name = who.name, realm = who.realm, class = who.class, rating = f.rating, notes = f.notes })
        if not entry then return nil, L[key] end
        return entry, nil, nil, said(entry, record), function() unremember(key, record) end
    end,
    focus = function(p) return p.note end,
})

Actions.AddMenu(20, function(add, key, _, who)
    if not on() or not who then return end
    local L = V3.L
    if Remember.Find(key) then
        add(L["No longer remember"], function() remove({ key }) end)
    else
        add(L["Remember"], function() remember(who) end)
    end
end)

local function told(entry, text) V3.Print(text:format(Names.Display(entry.name, entry.realm, Classes.Hex(entry.class)))) end

V3.Menus.Add(20, function(root, p)
    if not on() or Blacklist.Find(p.key) then return end
    local L, e = V3.L, Remember.Find(p.key)
    if e then
        root:CreateButton(L["Edit remembered player"], function() Main:Open("remember"); V3.EditPlayer(p.key) end)
        local sub = root:CreateButton(L["Rating"])
        for n = 5, 1, -1 do
            sub:CreateButton(Remember.Stars(n, 12), function() if Remember.Update(p.key, { rating = n }) then told(e, L["Rated: %s"]) end end)
        end
        root:CreateButton(L["No longer remember"], function() if #Remember.Remove({ p.key }) > 0 then told(e, L["No longer remembered: %s"]) end end)
        return
    end
    local sub = root:CreateButton(L["Remember"])
    for n = 5, 1, -1 do
        sub:CreateButton(Remember.Stars(n, 12), function()
            local entry = Remember.Add({ name = p.name, realm = p.realm, class = p.class, rating = n })
            if entry then told(entry, L["Remembered: %s"]) end
        end)
    end
end)

V3.AddTargetCommand("remember", function(p, args)
    local L = V3.L
    if not on() then V3.Print(L["Remembering players is switched off in the settings."]) return end
    local b = Blacklist.Find(p.key)
    if b then V3.Print(L["%s is already on your blacklist."]:format(Names.Display(b.name, b.realm, Classes.Hex(b.class)))) return end
    local n = tonumber(args:match("^%s*([1-5])%s*$"))
    local e = Remember.Find(p.key)
    if e then
        if n then
            if Remember.Update(p.key, { rating = n }) then told(e, L["Rated: %s"]) end
        else
            Main:Open("remember"); V3.EditPlayer(p.key)
        end
        return
    end
    local entry = Remember.Add({ name = p.name, realm = p.realm, class = p.class, unit = "target", rating = n })
    if entry then told(entry, L["Remembered: %s"]) end
end)

local BRAND, GREEN, DIM = "|cff9b59b6NBK|r ", "|cff5cb85c%s|r", "|cff888c99%s|r"

V3.UnitTooltip.Add(20, function(tooltip, key)
    if not on() or not S.Get("remember.tooltip") then return end
    local e = Remember.Find(key)
    if not e then return end
    local L = V3.L
    local function line(label, value) tooltip:AddLine(DIM:format(label .. ":") .. " " .. value, 0.8, 0.9, 0.8, true) end
    tooltip:AddLine(" ")
    tooltip:AddDoubleLine(BRAND .. GREEN:format(L["Remembered"]), Remember.Stars(e.rating, 14), 1, 1, 1, 1, 1, 1)
    if filled(e.notes) then line(L["Notes"], Names.Note(e.notes)) end
    if filled(e.zone) then line(L["Added in"], e.zone) end
    if filled(e.run) then line(L["Run"], e.run) end
    return true
end)

local TEXTS = { "name", "realm", "class", "role", "notes", "zone", "run", "addedBy", "guid", "formerNames" }

local PLAIN = { "name", "realm", "class", "rating", "notes", "role", "addedAt", "zone", "addedBy", "run", "guid" }

local function keyOf(e) return (Names.Key(e.name, e.realm)) end

local spec = {
    name = "Remember", label = "Remember",
    entries = function() return Remember.All() end,
    key = keyOf,
    has = function(key) return Remember.Find(key) ~= nil end,
    record = function(e)
        local r = { addedAt = e.addedAt, rating = e.rating }
        for _, field in ipairs(TEXTS) do if filled(e[field]) then r[field] = e[field] end end
        return r
    end,
    plain = function(f)
        if #f < 2 then return false end
        local r = {}
        for i, field in ipairs(PLAIN) do r[field] = f[i] end
        r.rating, r.addedAt = tonumber(f[4]), tonumber(f[7])
        return r
    end,

    row = function(e)
        return { e.name, e.realm or "", e.class or "", tostring(e.rating or 4), e.notes or "", e.role or "",
            tostring(e.addedAt or 0), e.zone or "", e.addedBy or "", e.run or "", e.guid }
    end,
    parse = function(r)
        if type(r.name) ~= "string" then return nil end
        local entry = {}
        for _, field in ipairs(TEXTS) do if type(r[field]) == "string" and r[field] ~= "" then entry[field] = r[field] end end
        entry.realm = entry.realm or ""
        if not Classes.COLORS[entry.class] then entry.class = nil end
        if not V3.Guids.Valid(entry.guid) then entry.guid = nil end
        if entry.formerNames and entry.formerNames:find("[|%c]") then entry.formerNames = nil end
        if type(r.rating) == "number" then entry.rating = Remember.Rating(r.rating) end
        local at = type(r.addedAt) == "number" and r.addedAt or 0
        entry.addedAt = at > 0 and at <= time() and at or nil

        if entry.name:find("[|%c]") or (V3.flavor ~= "forever" and entry.name:find("%S%s+%S")) then return nil end
        return entry
    end,

    apply = function(entry, mode)
        local key = keyOf(entry)
        if Blacklist.Find(key) then return "skipped" end
        local old = Remember.Find(key)
        if old and mode == "merge" then return "skipped" end
        local new = {}
        for field, value in pairs(old or {}) do new[field] = value end
        for field, value in pairs(entry) do new[field] = value end
        local _, name, realm = Names.Key(new.name, new.realm)
        new.name, new.realm = name, realm
        new.rating, new.notes, new.zone = Remember.Rating(new.rating), new.notes or "", new.zone or ""
        new.addedAt = new.addedAt or time()
        Remember.Put({ { key = key, entry = new } }, { replace = true })
        return old and "overwritten" or "added"
    end,
}
V3.Exchange.Register("remember", spec)

local old = {}
for k, v in pairs(spec) do old[k] = v end
old.hidden = true
V3.Exchange.Register("rememberme", old)

local function ratings()
    local L, items = V3.L, {}
    for n = 5, 1, -1 do
        items[#items + 1] = { label = L[n == 1 and "1 star" or ("%d stars"):format(n)], value = 0, color = "star",
            match = function(e) return Remember.Rating(e.rating) == n end }
    end
    for _, e in pairs(Remember.All()) do
        local item = items[6 - Remember.Rating(e.rating)]
        item.value = item.value + 1
    end
    return items
end
V3.Stats.AddSection({ key = "ratings", order = 70, title = "Remembered by rating", name = "Rating", kind = "bars", page = "remember", shown = on,
    events = { "REMEMBER_CHANGED" }, items = ratings })
V3.Stats.AddSection({ key = "remembered", order = 80, title = "Remembered per month", name = "Added", kind = "columns", page = "remember", shown = on,
    events = { "REMEMBER_CHANGED" }, items = function() return V3.Stats.PerMonth(Remember.All(), "addedAt") end })
