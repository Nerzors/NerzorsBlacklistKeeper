local _, V3 = ...
local ui, Main, Actions, Tools, Names, Classes, Reasons, Blacklist, History, Ignore, Cleanup = V3.UI, V3.Main, V3.Actions, V3.Tools, V3.Names, V3.Classes, V3.Reasons, V3.Blacklist, V3.History, V3.Ignore, V3.Cleanup

local list
local stale = {}

local function set(id) return function() return V3.Settings.Get("list." .. id) end end
local function realms() return V3.flavor ~= "forever" and not V3.Settings.Get("list.oneColumn") end
local function filled(s) if s and s ~= "" then return s end end

local function nameCell(e)
    local hex = V3.Settings.Get("list.classColor") and Classes.Hex(e.class) or nil
    return Names.Display(e.name, not realms() and e.realm or nil, hex)
end

local SPEC = {
    key = "blacklist", title = "Blacklist",
    list = function()
        if list and list.filter == "stale" then
            stale = {}
            for _, key in ipairs(Cleanup.Stale()) do stale[key] = true end
        end
        return Blacklist.All()
    end,
    sort = { "added", true },
    columns = {
        { key = "name", text = "Name", width = 200, sort = "name", class = true, cell = nameCell,
            icons = function(e, key)
                local L, t = V3.L, {}
                if e.pinned then t[#t + 1] = { "pinned", L["Pinned - auto-cleanup never removes this entry"], "accent" } end
                if Ignore.Find(key) then t[#t + 1] = { "ignored", L["Ignored on this character"] } end
                return t
            end },
        { key = "realm", text = "Realm", width = 120, drop = 4, sort = "realm", show = realms, cell = function(e) return not Names.Streaming() and e.realm or "" end },
        { key = "class", text = "Class", width = 100, drop = 5, sort = "class", show = function() return V3.Settings.Get("list.class") == "name" end,
            cell = function(e) return V3.Search.ClassName(e.class) end },
        { key = "reason", text = "Reason", sort = "reason", cell = function(e) return Reasons.Text(filled(e.reason)) or "-" end,
            note = function(e) return filled(e.notes) end },
        { key = "zone", text = "Zone", drop = 2, sort = "zone", show = set("zone"), fit = { 90, 200 }, cell = function(e) return filled(e.zone) or "-" end },
        { key = "added", text = "Added", width = 104, drop = 1, sort = "added", desc = true, show = set("added"), cell = function(e) return V3.FormatDate(e.addedAt) end },
        { key = "seen", text = "Last seen", width = 128, drop = 3, sort = "seen", desc = true, show = set("seen"),
            cell = function(e)
                return V3.FormatDate(e.lastSeen) .. (e.lastSeen and (e.encounterCount or 0) > 0 and (" (%d)"):format(e.encounterCount) or "")
            end },
    },
    filters = {
        { key = "all", text = "All", fn = nil },
        { key = "pinned", text = "Pinned", fn = function(e) return e.pinned end },
        { key = "muted", text = "Muted", fn = function(e) return e.mute ~= false end },
        { key = "loud", text = "Not muted", fn = function(e) return e.mute == false end },
        { key = "private", text = "Private", fn = function(e) return e.shareable == false end, show = function() return V3.Sync ~= nil end },
        { key = "stale", text = "Clean-up", fn = function(_, key) return stale[key] end, show = function() return list.filter == "stale" end },
    },
    banner = function(view)
        if view.filter ~= "stale" then return end
        local L, n, age = V3.L, #view.items, Cleanup.Age()
        local acts = { { L["Back"], function() view:Open() end } }
        if n > 0 then table.insert(acts, 1, { L["Remove now"], function() Tools.Cleanup(true) end, true }) end
        return { acts = acts, text = n == 0 and L["No entry is older than %s."]:format(age)
            or n == 1 and L["1 entry older than %s. Pin it to keep it."]:format(age)
            or L["%d entries older than %s. Pin the ones you want to keep."]:format(n, age) }
    end,
    rows = {
        { image = function(e) return e.mute ~= false and "act-mute" or "act-unmute" end,
            tip = function(e) return e.mute ~= false and V3.L["Chat muted. Click: unmute"] or V3.L["Not muted. Click: mute"] end,
            onClick = function(key, e) Actions.Mute({ key }, e.mute == false) end },
        { image = function() return "close" end, tip = function() return V3.L["Remove from blacklist"] end, onClick = function(key) Actions.Remove({ key }) end },
    },
    bulk = function()
        local L, t = V3.L, {}

        t[#t + 1] = { L["Mute (short)"], function(keys) Actions.Mute(keys, true) end }
        t[#t + 1] = { L["Unmute (short)"], function(keys) Actions.Mute(keys, false) end }
        if V3.Sync then
            t[#t + 1] = { L["Shareable"], function(keys) Actions.Share(keys, true) end }
            t[#t + 1] = { L["Private"], function(keys) Actions.Share(keys, false) end }
            t[#t + 1] = { L["Share..."], function(keys) V3.Sync.Window("blacklist", keys) end }
        end
        t[#t + 1] = { L["Export"], Tools.Export }
        t[#t + 1] = { L["Remove"], Actions.Remove, true }
        return t
    end,
    empty = { "nav-blacklist", "Your blacklist is empty", "Players you don't want to play with any more are listed here. Add the first one, or right-click a player in the game.", "Add player",
        function() V3.AddPlayer({}) end },
}

local PAD, ROW = 18, 30

local function historyRow(list)
    local r = CreateFrame("Frame", nil, list)
    r.bg = ui:Fill(r, "BACKGROUND", "panel", 0); r.bg:SetAllPoints()
    r.class = V3.ClassIcon(r, 18); r.class:SetPoint("LEFT", 8, 0)
    r.name = ui:Text(r, "", 13, "text"); r.name:SetPoint("LEFT", 31, 0); r.name:SetWordWrap(false); r.name:SetWidth(210)
    r.back = ui:Button(r, { text = V3.L["Restore"], height = 22, onClick = function()
        local L, record = V3.L, r.item
        local entry, err = History.Restore(record)
        Main:Say(entry and L["Restored: %s"]:format(Actions.Name(entry)) or err == "already blacklisted" and L["%s is already on your blacklist."]:format(Actions.Name(record.entry)) or L[err])
    end })
    r.back:SetPoint("RIGHT", -6, 0)
    r.date = ui:Text(r, "", 12, "muted", "RIGHT"); r.date:SetPoint("RIGHT", r.back, "LEFT", -12, 0)
    r.reason = ui:Text(r, "", 13, "muted"); r.reason:SetPoint("LEFT", 250, 0); r.reason:SetPoint("RIGHT", r.date, "LEFT", -10, 0); r.reason:SetWordWrap(false)
    return r
end
local function fillHistory(r, record)
    local e = record.entry
    ui:Paint(r.bg, "fill", "panel", r.index % 2 == 0 and 1 or 0)
    r.class:Class(e.class)
    r.name:SetText(Actions.Name(e))
    r.reason:SetText(Reasons.Text(filled(e.reason)) or "-")
    r.date:SetText(V3.FormatDateTime(record.at))
end

local SOURCE = { autoCleanup = "Auto-cleanup", cleanup = "Clean-up", clear = "Delete everything", import = "Import (replace)", selection = "Selection", ignoreManager = "Ignore list", deleted = "Characters that no longer exist" }

local function makeHistory(parent)
    local L = V3.L
    local h = CreateFrame("Frame", nil, parent)
    h.tab = "own"
    h.title = ui:Text(h, L["History of removals"], 19, "text"); h.title:SetPoint("TOPLEFT", PAD, -12)
    h.back = ui:Button(h, { text = L["Back"], onClick = function() h.leave() end }); h.back:SetPoint("TOPRIGHT", -PAD, -9)
    h.all = ui:Button(h, { text = L["Restore all"], onClick = function() Main:Say(L["Restored: %d"]:format(History.RestoreRun())) end })
    h.all:SetPoint("RIGHT", h.back, "LEFT", -8, 0)
    h.tabs = {}
    for i, t in ipairs({ "own", "run" }) do
        h.tabs[i] = ui:Button(h, { text = "", style = "chip", onClick = function() h.tab = t; h.list.offset = 0; Main:Draw() end })
    end
    h.info = ui:Text(h, "", 12, "muted")
    h.list = ui:List(h, { rowHeight = ROW, make = historyRow, fill = fillHistory })
    h.none = ui:Text(h, "", 13, "muted", "CENTER"); h.none:SetPoint("CENTER")
    function h:Draw(width)
        local run = History.Run()
        local own, items = History.Manual(), run and run.items or {}
        self.tabs[1]:Label(("%s (%d)"):format(L["By hand"], #own)); self.tabs[1]:Select(self.tab == "own")
        self.tabs[2]:Label(("%s (%d)"):format(L["Last clean-up"], #items)); self.tabs[2]:Select(self.tab == "run")
        local y = 44 + ui:Flow(self.tabs, width - 2 * PAD, PAD, 44) + 8
        local shown = self.tab == "own" and own or items
        self.info:SetShown(self.tab == "run" and run ~= nil)
        if self.info:IsShown() then
            self.info:SetText(("%s, %s"):format(L[SOURCE[run.source] or run.source], V3.FormatDateTime(run.at)))
            self.info:ClearAllPoints(); self.info:SetPoint("TOPLEFT", PAD, -y)
            y = y + 22
        end
        self.all:SetShown(self.tab == "run" and #items > 0)
        self.list:SetShown(#shown > 0)
        self.list:ClearAllPoints(); self.list:SetPoint("TOPLEFT", PAD, -y); self.list:SetPoint("BOTTOMRIGHT", -PAD, 8)
        self.list:Set(shown, true)
        self.none:SetText(self.tab == "own" and L["Nothing removed yet."] or L["No clean-up yet."])
        self.none:SetShown(#shown == 0)
    end
    return h
end

local CHIPS = {}
SPEC.views = CHIPS

local function make(parent)
    local page = CreateFrame("Frame", nil, parent)
    local history, guilds
    page.current = "players"
    local function guildList()
        if not guilds then
            guilds = V3.GuildList(page, CHIPS)
            guilds:SetAllPoints()
            page.guilds = guilds
        end
        return guilds
    end
    local function show(which)
        page.current = which
        if which == "guilds" then guildList():Open() else list:Open() end
        Main:Draw()
    end
    CHIPS[1] = { text = "Players", on = function() return page.current ~= "guilds" end, go = function() show("players") end }
    CHIPS[2] = { text = "Guilds", on = function() return page.current == "guilds" end, go = function() show("guilds") end }
    SPEC.buttons = { { text = function() return V3.L["Tools"] end, onClick = function(b) Tools.Menu(b) end }, { text = function()
        local run = History.Run()
        local n = #History.Manual() + (run and #run.items or 0)
        return n > 0 and ("%s (%d)"):format(V3.L["History"], n) or Blacklist.Count() > 0 and V3.L["History"] or nil
    end, onClick = function() page:ShowHistory(true) end } }
    list = V3.ListPage(page, SPEC)
    list:SetAllPoints()
    page.list = list
    function page:ShowHistory(on)
        self.inHistory = on
        if on and not history then
            history = makeHistory(page)
            history:SetAllPoints()
            history.leave = function() page:ShowHistory(false) end
            page.history = history
        end
        if on then history.tab = "own" end
        Main:Draw()
    end
    function page:Open(o)
        self.inHistory = false
        if o and o.view then self.current = o.view == "guilds" and "guilds" or "players" end
        if self.current == "guilds" then guildList():Open(o) else list:Open(o) end
    end
    function page:Draw(width)
        local now = self.current == "guilds" and guildList() or list
        list:SetShown(not self.inHistory and now == list)
        if guilds then guilds:SetShown(not self.inHistory and now == guilds) end
        if history then history:SetShown(self.inHistory) end
        if self.inHistory then history:Draw(width) else now:Draw(width) end
    end
    V3.On("BLACKLIST_CHANGED", function() list.dirty = true end)
    return page
end

Main.AddPage({ key = "blacklist", order = 20, name = "Blacklist", icon = "nav-blacklist", count = Blacklist.Count, make = make })
