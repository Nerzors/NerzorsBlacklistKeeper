local _, V3 = ...
local Names, Classes, Reasons, Blacklist, Search = V3.Names, V3.Classes, V3.Reasons, V3.Blacklist, V3.Search

local Stats = {}
V3.Stats = Stats

local TOP, MONTHS, DAY = 8, 12, 86400
Stats.TOP, Stats.MONTHS = TOP, MONTHS

local MONTH_KEYS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
function Stats.MonthName(m) return V3.L[MONTH_KEYS[m]] end

local function trim(s) return type(s) == "string" and s:match("^%s*(.-)%s*$") or "" end

function Stats.Months(n)
    local now, t = date("*t", time()), {}
    for back = (n or MONTHS) - 1, 0, -1 do
        local m, y = now.month - back, now.year
        while m <= 0 do m, y = m + 12, y - 1 end
        t[#t + 1] = { key = ("%04d-%02d"):format(y, m), month = m, year = y }
    end
    return t
end

function Stats.PerMonth(list, field)
    local items, at = {}, {}
    for i, m in ipairs(Stats.Months()) do
        local key = m.key
        items[i] = { label = Stats.MonthName(m.month), text = ("%s %d"):format(Stats.MonthName(m.month), m.year), value = 0,
            match = function(e) return type(e[field]) == "number" and date("%Y-%m", e[field]) == key end }
        at[key] = items[i]
    end
    for _, e in pairs(list) do
        local item = type(e[field]) == "number" and at[date("%Y-%m", e[field])]
        if item then item.value = item.value + 1 end
    end
    return items
end

function Stats.Ranked(list, by, o)
    o = o or {}
    local groups, items = {}, {}
    for key, e in pairs(list) do
        local group, label = by(e, key)
        local item = groups[group]
        if not item then
            item = { label = label, value = 0, color = o.color and o.color(group) or nil,
                match = function(x, k) return (by(x, k)) == group end }
            groups[group] = item
            items[#items + 1] = item
        end
        item.value = item.value + 1
    end

    table.sort(items, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.label < b.label
    end)
    for i = #items, (o.top or TOP) + 1, -1 do items[i] = nil end
    return items
end

local function unknown() return V3.L["Unknown"] end

local function reason(e)
    local r = trim(e.reason)
    if r == "" then return "", V3.L["No reason"] end
    return r, Reasons.Text(r)
end

local function zone(e)
    local z = trim((trim(e.zone):gsub("%s*%+%d+$", "")))
    if z == "" then return "", unknown() end
    return z, z
end
local function class(e)
    local c = type(e.class) == "string" and e.class or ""
    local name = c ~= "" and Search.ClassName(c) or ""
    return c, name ~= "" and name or unknown()
end
local function realm(e)
    local r = trim(e.realm)
    if r == "" then return "", unknown() end
    return r, r
end
local function classColor(c) return c ~= "" and Classes.Hex(c) or nil end

function Stats.Tiles()
    local L, list, cutoff = V3.L, Blacklist.All(), time() - 30 * DAY
    local total, new, seen = 0, 0, 0
    for _, e in pairs(list) do
        total = total + 1
        if type(e.addedAt) == "number" and e.addedAt >= cutoff then new = new + 1 end
        seen = seen + (tonumber(e.encounterCount) or 0)
    end
    return {
        { label = L["Entries"], value = total, match = function() return true end },
        { label = L["New (30 days)"], value = new, match = function(e) return type(e.addedAt) == "number" and e.addedAt >= cutoff end },
        { label = L["Encounters"], value = seen },
    }
end

local function seen()
    local items = {}
    for key, e in pairs(Blacklist.All()) do
        local n = tonumber(e.encounterCount) or 0
        if n > 0 then
            items[#items + 1] = { label = Names.Display(e.name, e.realm), value = n, color = classColor(class(e)), key = key }
        end
    end
    table.sort(items, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.label < b.label
    end)
    for i = #items, TOP + 1, -1 do items[i] = nil end
    return items
end

local sections, heard = {}, {}
function Stats.AddSection(s)
    sections[#sections + 1] = s
    table.sort(sections, function(a, b) return a.order < b.order end)
    for _, event in ipairs(s.events or {}) do
        if not heard[event] then
            heard[event] = true
            V3.On(event, function() V3.Fire("STATS_CHANGED") end)
        end
    end
end

Stats.AddSection({ key = "months", order = 10, title = "New entries per month", name = "Added", kind = "columns",
    items = function() return Stats.PerMonth(Blacklist.All(), "addedAt") end })
Stats.AddSection({ key = "reasons", order = 20, title = "Top reasons", name = "Reason", kind = "bars",
    items = function() return Stats.Ranked(Blacklist.All(), reason) end })
Stats.AddSection({ key = "zones", order = 30, title = "Top zones", name = "Zone", kind = "bars",
    items = function() return Stats.Ranked(Blacklist.All(), zone) end })
Stats.AddSection({ key = "classes", order = 40, title = "By class", name = "Class", kind = "bars",
    items = function() return Stats.Ranked(Blacklist.All(), class, { color = classColor }) end })
Stats.AddSection({ key = "seen", order = 50, title = "Met again most often", kind = "bars", items = seen })

Stats.AddSection({ key = "realms", order = 60, title = "Top realms", name = "Realm", kind = "bars", wide = true,
    shown = function() return V3.flavor ~= "forever" end,
    items = function() return Stats.Ranked(Blacklist.All(), realm) end })

function Stats.Sections()
    local out = {}
    for _, s in ipairs(sections) do
        if not s.shown or s.shown() ~= false then
            local ok, items = pcall(s.items)
            if not ok then
                V3.Error(items)
            else
                local sum = 0
                for _, item in ipairs(items) do sum = sum + item.value end
                if sum > 0 then
                    out[#out + 1] = { key = s.key, title = s.title, name = s.name, kind = s.kind, wide = s.wide, page = s.page or "blacklist", items = items }
                end
            end
        end
    end
    return out
end
