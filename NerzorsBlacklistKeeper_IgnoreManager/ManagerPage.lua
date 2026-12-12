local V3 = _G.NBK
if not V3 then return end
local ui, Main, Card, Actions, Blacklist, Reasons, Ignore, Manager, S =
    V3.UI, V3.Main, V3.Card, V3.Actions, V3.Blacklist, V3.Reasons, V3.Ignore, V3.IgnoreManager, V3.Settings

local PANE, ROW = 300, 36

local function others()
    local t = {}
    for _, c in ipairs(Manager.Chars()) do if not c.me then t[#t + 1] = c end end
    return t
end

local function who(key, e)
    e = e or Blacklist.Find(key) or {}
    return { key = key, name = e.name, realm = e.realm, class = e.class }
end

local function everywhere(list, on)
    local L = V3.L
    if #list == 0 then return end
    local now, planned, cancelled, undo = Manager.Everywhere(list, on)
    local text = (on and L["Ignore everywhere: %d now, %d planned"] or L["Remove everywhere: %d now, %d planned"]):format(now, planned)
    if cancelled > 0 then text = text .. ", " .. L["%d plans cancelled"]:format(cancelled) end
    Main:Say(text, undo)
end
local function keys(list, on)
    local t, rows = {}, Manager.Players()
    for _, key in ipairs(list) do t[#t + 1] = who(key, rows[key]) end
    everywhere(t, on)
end

local function forget(c)
    local L = V3.L
    ui:Confirm({
        id = "ignoreForget", title = L["Ignore manager"], danger = true, yes = L["Remove"], no = L["Cancel"],
        text = L["Remove %s from the Ignore manager? NBK forgets the list it saved for this character and what was planned there. The game's own list stays; a login with the character brings it back."]:format(Manager.CharName(c)),
        onYes = function() if Manager.Forget(c.key) then Main:Say(L["Removed from the Ignore manager: %s"]:format(Manager.CharName(c))) end end,
    })
end

local STATE = { ignored = "Ignored", ["not"] = "Not ignored", add = "Planned: ignore at its next login", del = "Planned: remove at its next login",
    gone = "No longer exists - the game removes it at the next login" }

local function ordered(key)
    local mine, busy, rest = {}, {}, {}
    for _, c in ipairs(Manager.Chars()) do
        local state, j = Manager.State(c, key)
        local item = { c = c, state = state, job = j }
        if c.me then mine[1] = item elseif state ~= "not" then busy[#busy + 1] = item else rest[#rest + 1] = item end
    end
    for _, list in ipairs({ busy, rest }) do for _, x in ipairs(list) do mine[#mine + 1] = x end end
    return mine
end

local function charRow(pane)
    local L = V3.L
    local r = CreateFrame("Button", nil, pane.scroll.child)
    r:SetHeight(ROW)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.bg = ui:Fill(r, "BACKGROUND", "hover", 0); r.bg:SetAllPoints()
    r.name = ui:Text(r, "", 13, "text"); r.name:SetPoint("TOPLEFT", 6, -3); r.name:SetWordWrap(false)
    r.state = ui:Text(r, "", 12, "muted"); r.state:SetPoint("TOPLEFT", 6, -19); r.state:SetWordWrap(false)
    r.switch = ui:Switch(r, { onToggle = function() r:Do("LeftButton") end })
    r.switch:SetPoint("RIGHT", -6, 0)
    function r:Do(mouse)
        local c = self.item and self.item.c
        if not c then return end
        if mouse == "RightButton" then
            local items = {
                { text = L["Copy list from here..."], onClick = function() V3.IgnoreTools.Copy(c.key) end },
                { text = L["Export this list..."], onClick = function() V3.IgnoreTools.Export(c.key) end },
            }
            if not c.me then
                items[#items + 1] = { separator = true }
                items[#items + 1] = { text = L["Remove from the Ignore manager..."], onClick = function() forget(c) end, danger = true }
            end
            return ui:Menu(nil, items)
        end
        Manager.Toggle(c, pane.who)
        Main:Draw()
    end
    r:SetScript("OnClick", function(s, mouse) s:Do(mouse) end)
    r:SetScript("OnEnter", function(s)
        ui:Paint(s.bg, "fill", "hover", 1)
        if s.item then ui:ShowTip(s, s.item.c.me and L["Right-click: copy or export this list"] or L["Right-click: copy or export this list, or remove the character from the Ignore manager"]) end
    end)
    r:SetScript("OnLeave", function(s) ui:Paint(s.bg, "fill", "hover", 0); ui:HideTip() end)
    return r
end

local function makePane(view)
    local L = V3.L
    local p = CreateFrame("Frame", nil, view)
    local edge = ui:Line(p, nil, nil, 1, true); edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT")
    p.none = ui:Text(p, L["Pick a player on the left: here you see him on every character."], 13, "muted", "CENTER")
    p.none:SetPoint("LEFT", 20, 0); p.none:SetPoint("RIGHT", -6, 0)
    p.class = V3.ClassIcon(p, 18); p.class:SetPoint("TOPLEFT", 14, -2)
    p.name = ui:Text(p, "", 15, "text"); p.name:SetPoint("TOPLEFT", 38, -2); p.name:SetWordWrap(false)
    p.info = ui:Text(p, "", 12, "muted"); p.info:SetPoint("TOPLEFT", 14, -26); p.info:SetWordWrap(false)
    p.card = ui:Link(p, { text = L["Open card"], onClick = function() Main:Select(p.who.key, p.who) end })
    p.card:SetPoint("TOPLEFT", 12, -44)
    p.all = ui:Button(p, { text = L["Ignore everywhere"], height = 24, onClick = function() everywhere({ p.who }, true) end })
    p.nothing = ui:Button(p, { text = L["Remove everywhere"], height = 24, onClick = function() everywhere({ p.who }, false) end })
    p.scroll = ui:Scroll(p)
    p.rows = {}
    p.view = view
    return p
end

local function drawPane(p, w)
    local L, view = V3.L, p.view
    local e = view.picked and Manager.Players()[view.picked]
    local parts = { p.class, p.name, p.info, p.card, p.all, p.nothing, p.scroll }
    for _, x in ipairs(parts) do x:SetShown(e ~= nil) end
    p.none:SetShown(e == nil)
    p.none:SetWidth(w - 26)
    if not e then for _, r in ipairs(p.rows) do r:Hide() end; p.scroll.bar:Hide(); return end
    p.who = who(e.key, e)

    local x = p.class:Class(e.class) and 38 or 14
    p.name:ClearAllPoints(); p.name:SetPoint("TOPLEFT", x, -2)
    p.name:SetText(V3.Names.Display(e.name, e.realm, e.class and V3.Classes.Hex(e.class) or nil)); p.name:SetWidth(w - x - 6)
    local entry = e.entry
    p.info:SetText(entry and L["Blacklist"] .. ": " .. (entry.reason ~= "" and Reasons.Text(entry.reason) or L["no reason logged"]) or L["Not on the blacklist"])
    p.info:SetWidth(w - 20)
    p.all:ClearAllPoints(); p.all:SetPoint("TOPLEFT", 12, -70); p.all:SetWidth(w - 18)
    p.nothing:ClearAllPoints(); p.nothing:SetPoint("TOPLEFT", 12, -98); p.nothing:SetWidth(w - 18)
    p.scroll:ClearAllPoints(); p.scroll:SetPoint("TOPLEFT", 8, -132); p.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local list, cw = ordered(e.key), w - 22
    p.scroll.child:SetWidth(cw)
    for i, x in ipairs(list) do
        local r = p.rows[i] or charRow(p)
        p.rows[i], r.item = r, x
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW); r:SetWidth(cw)
        local name = Manager.CharName(x.c)
        r.name:SetText(x.c.me and L["%s (this one)"]:format(name) or name); r.name:SetWidth(cw - 60)
        local state = STATE[x.state]
        if x.job and x.job.failed == "full" then state = "Planned: ignore - last time the list was full" end
        r.state:SetText(L[state]); r.state:SetWidth(cw - 60)
        ui:Paint(r.state, "text", (x.state == "add" or x.state == "del") and "accent" or "muted")
        r.switch:Set(x.state == "ignored" or x.state == "add")
        r.switch:Usable(x.state ~= "gone")

        r:SetAlpha((x.c.me or x.state ~= "not") and 1 or 0.55)
        r:Show()
    end
    for i = #list + 1, #p.rows do p.rows[i]:Hide() end
    p.scroll:Fit(#list * ROW)
end

local function where(e)
    local L = V3.L
    local text = L["%d of %d"]:format(e.on, e.of)
    if e.planned > 0 then text = text .. " + " .. L["planned"] end
    return text
end
local function reason(e)
    if not e.entry then return "-" end
    local r = e.entry.reason
    return r and r ~= "" and Reasons.Text(r) or V3.L["no reason logged"]
end

local SPEC = {
    key = "ignoreAll", title = "Ignore list",
    views = V3.IgnorePage.CHIPS,
    list = Manager.Players,
    sort = { "name", false },
    columns = {
        { key = "name", text = "Name", width = 200, sort = "name", class = true, cell = Actions.Name,
            icons = function(e) return e.gone and { { "close", V3.L["No longer exists"], "danger" } } or {} end },
        { key = "where", text = "Ignored", width = 130, desc = true, sort = function(e) return e.on * 100 + e.planned end, cell = where },
        { key = "reason", text = "Blacklist", drop = 1, sort = function(e) return e.entry and V3.Search.Fold(reason(e)) or "" end, cell = reason },
    },
    filters = {
        { key = "all", text = "All" },
        { key = "planned", text = "Planned", fn = function(e) return e.planned > 0 end },
        { key = "some", text = "Not everywhere", fn = function(e) return e.on < e.of end },
        { key = "new", text = "Not on the blacklist", fn = function(e) return e.entry == nil end },

        { key = "gone", text = "No longer exists", fn = function(e) return e.gone end },
        { key = "stale", text = "Not seen for a long time", fn = function(e) return Manager.IsStale(e, Manager.Months()) end },
    },
    buttons = { V3.IgnorePage.ToolsButton("all") },

    banner = function(view)
        local full, L = Manager.Full(), V3.L
        if #full == 0 then return nil end
        local t = {}
        for _, x in ipairs(full) do t[#t + 1] = ("%s %d/%d"):format(Manager.CharName(x.c), x.used, Ignore.CAP) end
        local acts = {}
        if view.filter ~= "stale" then acts[1] = { L["Not seen for a long time"], function() view:Open({ filter = "stale" }) end } end
        return { text = L["Ignore list almost full: %s"]:format(table.concat(t, ", ")), acts = acts }
    end,
    rows = {
        { image = function() return "act-add" end, shown = function(e) return e.entry == nil end, tip = function() return V3.L["Add to blacklist"] end,
            onClick = function(key, e) V3.AddPlayer({ key = key, name = e.name, realm = e.realm, class = e.class }) end },
    },
    bulk = function()
        local L = V3.L
        return { { L["Export..."], function(list) V3.IgnoreTools.Export("*", list) end },
            { L["Ignore everywhere"], function(list) keys(list, true) end }, { L["Remove everywhere"], function(list) keys(list, false) end, true } }
    end,
    side = { width = PANE, make = makePane, draw = drawPane },
    tail = function() return (" · %s"):format(V3.L["%d characters"]:format(#Manager.Chars())) end,
    hint = "Each character counts once you logged in with it. Changes on another one happen at its next login.",
    empty = { "nav-ignore", "Nobody is ignored", "On none of your characters. Log in once with each, so NBK knows its list." },
}

V3.IgnorePage.AddView({ key = "all", text = "All characters", order = 20, make = function(parent)
    local view = V3.ListPage(parent, SPEC)
    local open = view.Open

    function view:Open(o)
        open(self, o)
        if o and o.pick then self.picked, Main.reveal = o.pick, o.pick end
    end
    for _, event in ipairs({ "BLACKLIST_CHANGED", "IGNORE_CHANGED" }) do V3.On(event, function() view.dirty = true end) end
    return view
end })

local function elsewhere(key)
    local list, n = others(), 0
    for _, ch in ipairs(list) do
        local state = Manager.State(ch, key)
        if state == "ignored" or state == "add" then n = n + 1 end
    end
    return n, #list
end

V3.IgnoreCardLine = function(w)
    if #others() == 0 then return nil end
    local n, of = elsewhere(w.key)
    return V3.L["and on %d of %d other characters"]:format(n, of), function()
        local key = w.key
        Card:Close()
        Main:Open("ignore", { view = "all", pick = key })
    end
end

Actions.AddMenu(70, function(add, key, entry, w)
    if not w or not Ignore.Available() or #others() == 0 then return end
    local L = V3.L
    add(L["Ignore everywhere"], function() everywhere({ who(key, w) }, true) end)
    add(L["Remove everywhere"], function() everywhere({ who(key, w) }, false) end)
end)

V3.Options.AddGroup("ignore", { name = "All characters", options = {
    { type = "switch", set = "ignore.autoQueue", name = "Run planned changes at login", text = "Otherwise NBK asks first. Nobody is taken off the blacklist by this.", words = "ignore manager automatically" },

    { type = "switch", set = "ignore.autoQueueBlacklist", name = "Put ignored players on the blacklist too", text = "When a planned change ignores a player, they go onto your blacklist as well.",
        words = "ignore manager automatically", dep = function() return S.Get("ignore.autoQueue") and not S.Get("ignore.autoImport") end },
    { type = "select", set = "ignore.staleMonths", name = "Not seen for a long time", text = "Ignored for longer than this, and NBK hasn't seen them since: for the filter and \"Clean up\".",
        choices = { { 3, "3 months" }, { 6, "6 months" }, { 12, "12 months" } }, words = "ignore manager clean up" },
} })
