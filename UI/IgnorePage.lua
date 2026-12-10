local _, V3 = ...
local ui, Main, Actions, Reasons, Ignore = V3.UI, V3.Main, V3.Actions, V3.Reasons, V3.Ignore

local IgnorePage = { CHIPS = {} }
V3.IgnorePage = IgnorePage

local NEAR = 5
local page
local views = {}

function IgnorePage.AddView(v)
    views[#views + 1] = v
    table.sort(views, function(a, b) return a.order < b.order end)
    for i = #IgnorePage.CHIPS, 1, -1 do IgnorePage.CHIPS[i] = nil end
    for i, x in ipairs(views) do
        IgnorePage.CHIPS[i] = { text = x.text, on = function() return page ~= nil and page.current == x.key end,
            go = function() IgnorePage.Show(x.key) end }
    end
end

function IgnorePage.ToolsButton(viewKey)
    return { text = function() return IgnorePage.tools and V3.L["Tools"] or nil end,
        onClick = function(b) if IgnorePage.tools then IgnorePage.tools(b, viewKey) end end }
end

local function reason(e)
    if not e.entry then return "-" end
    local r = e.entry.reason
    return r and r ~= "" and Reasons.Text(r) or V3.L["no reason logged"]
end

local SPEC = {
    key = "ignore", title = "Ignore list",
    views = IgnorePage.CHIPS,
    list = function()
        local t = {}
        for _, row in ipairs(Ignore.Rows()) do t[row.key] = row end
        return t
    end,
    sort = { "name", false },
    columns = {
        { key = "name", text = "Name", width = 220, sort = "name", class = true, cell = Actions.Name },
        { key = "since", text = "Ignored since", width = 130, drop = 1, desc = true, sort = function(e) return e.since or 0 end,
            cell = function(e)
                local date = V3.FormatDate(e.since)
                return e.before and V3.L["before %s"]:format(date) or date
            end },
        { key = "reason", text = "Blacklist", sort = function(e) return e.entry and V3.Search.Fold(reason(e)) or "" end, cell = reason,
            note = function(e) return e.entry and e.entry.notes ~= "" and e.entry.notes or nil end },
    },
    filters = {
        { key = "all", text = "All" },
        { key = "new", text = "Not on the blacklist", fn = function(e) return e.entry == nil end },
        { key = "listed", text = "On the blacklist", fn = function(e) return e.entry ~= nil end },
    },
    rows = {
        { image = function() return "act-add" end, shown = function(e) return e.entry == nil end,
            tip = function() return V3.L["Add to blacklist"] end, onClick = function(key) Actions.FromIgnore({ key }) end },
        { image = function() return "close" end, tip = function() return V3.L["Remove from ignore list"] end, onClick = function(key) Actions.Unignore({ key }) end },
    },
    bulk = function()
        local L = V3.L
        return { { L["Add to blacklist"], Actions.FromIgnore }, { L["No longer ignore"], Actions.Unignore, true } }
    end,
    buttons = { IgnorePage.ToolsButton("char") },
    tail = function() return (" / %d"):format(Ignore.CAP) end,
    color = function() return Ignore.Count() >= Ignore.CAP - NEAR and "danger" or "muted" end,
    hint = "The game doesn't store dates - \"Ignored since\" is when NBK first saw the entry.",
    empty = { "nav-ignore", "Nobody is ignored", function()

        return Ignore.IsReady() and "Your ignore list is empty. Players you ignore in the game show up here." or "The game has not sent your ignore list yet."
    end },
}

IgnorePage.AddView({ key = "char", text = "This character", order = 10, make = function(parent)
    local view = V3.ListPage(parent, SPEC)
    for _, event in ipairs({ "BLACKLIST_CHANGED", "IGNORE_CHANGED" }) do V3.On(event, function() view.dirty = true end) end
    return view
end })

local function list(key)
    local l = page.lists[key]
    if not l then
        for _, v in ipairs(views) do if v.key == key then l = v.make(page) end end
        if not l then return list("char") end
        l:SetAllPoints()
        page.lists[key] = l
    end
    return l
end

function IgnorePage.Show(key)
    if not page then return Main:Open("ignore", { view = key }) end
    page.current = key
    list(key):Open()
    Main:Draw()
end

local function make(parent)
    page = CreateFrame("Frame", nil, parent)
    page.current, page.lists = "char", {}
    function page:Open(o)
        Ignore.Request()
        if o and o.view then self.current = o.view end
        list(self.current):Open(o)
    end
    function page:Draw(width)
        local now = list(self.current)
        for _, l in pairs(self.lists) do l:SetShown(l == now) end
        now:Draw(width)
    end
    return page
end

Main.AddPage({ key = "ignore", order = 30, name = "Ignore list", icon = "nav-ignore", shown = Ignore.Available, count = Ignore.Count, make = make })
