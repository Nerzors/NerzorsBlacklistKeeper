local _, V3 = ...
local Options, Foreign = V3.Options, V3.Foreign

local External = {}
V3.External = External

local function wrong(where, what) error({ where .. ": " .. what }, 0) end
local function need(t, field, kind, where, optional)
    local v = t[field]
    if v == nil and optional then return nil end
    if type(v) ~= kind then wrong(where .. field, kind .. " expected, got " .. type(v)) end
    return v
end
local function title(t, where)
    local v = need(t, "title", "string", where)
    if not v:find("%S") then wrong(where .. "title", "empty") end
    return v
end
local function array(t, field, where)
    local v = need(t, field, "table", where)
    if #v == 0 then wrong(where .. field, "empty") end
    return v
end

local function choices(list, where)
    if type(list) ~= "table" then wrong(where, "table expected, got " .. type(list)) end
    local t = {}
    for i, c in ipairs(list) do
        if type(c) ~= "table" or c[1] == nil or type(c[2]) ~= "string" then wrong(("%s[%d]"):format(where, i), "{ value, text } expected") end
        t[i] = { c[1], c[2] }
    end
    if #t == 0 then wrong(where, "empty") end
    return t
end

local function report(err) pcall(geterrorhandler(), err) end

local inside = 0
local function call(x, what, check, fn, ...)
    inside = inside + 1
    local ok, v = pcall(fn, ...)
    inside = inside - 1
    local problem = ok and check and check(v) or not ok and type(v) == "table" and v[1]
    if problem then ok, v = false, ("%s: %s, %s: %s"):format(x.page.addon, x.name or "note", what, tostring(problem)) end
    if ok then x.bad[what] = nil return true, v end
    if not x.bad[what] then x.bad[what] = true; report(v) end
    return false
end

local function expect(kind)
    return function(v) if type(v) ~= kind then return kind .. " expected, got " .. type(v) end end
end
local ANSWER = {
    switch = function(v) if v ~= nil and type(v) ~= "boolean" then return "boolean expected, got " .. type(v) end end,
    range = expect("number"),
}

local source = {}
function source.Get(x)
    local ok, v = call(x, "get()", ANSWER[x.type], x.read)
    if not ok then v = x.default end
    if x.type == "switch" then return v and true or false end
    if x.type == "range" then return v or x.min end
    return v
end
function source.Set(x, v)
    call(x, "set()", nil, x.write, v)
    V3.Fire("EXTERNAL_CHANGED")
end

function source.IsChanged(x) return x.default ~= nil and source.Get(x) ~= x.default end
function source.Reset(x) if source.IsChanged(x) then source.Set(x, x.default) end end
function source.Text(text)
    if type(text) == "function" then text = text() end
    return text or ""
end

local function value(x, o, where)
    x.set, x.read, x.write = x, need(o, "get", "function", where), need(o, "set", "function", where)
    x.default = o.default
end

local TYPES = {}
function TYPES.switch(x, o, where)
    value(x, o, where)
    need(o, "default", "boolean", where, true)
end
function TYPES.select(x, o, where)
    value(x, o, where)
    if type(o.choices) == "function" then
        local fn, last = o.choices, {}
        x.choices = function()
            local ok, list = call(x, "choices()", nil, function() return choices(fn(), "choices") end)
            if ok then last = list end
            return last
        end
        return
    end
    x.choices = choices(o.choices, where .. "choices")
    if o.default == nil then return end
    for _, c in ipairs(x.choices) do if c[1] == o.default then return end end
    wrong(where .. "default", "not among the choices")
end
function TYPES.range(x, o, where)
    value(x, o, where)
    for _, k in ipairs({ "min", "max", "step" }) do x[k] = need(o, k, "number", where) end
    if x.min >= x.max then wrong(where .. "max", "has to be more than min") end
    if x.step <= 0 then wrong(where .. "step", "has to be more than 0") end
    local d = need(o, "default", "number", where, true)
    if d and (d < x.min or d > x.max) then wrong(where .. "default", "not between min and max") end
    local fn = need(o, "format", "function", where, true)
    if fn then
        x.format = function(v)
            local ok, text = call(x, "format()", expect("string"), fn, v)
            return ok and text or ("%g"):format(v)
        end
    end
end
function TYPES.button(x, o, where)
    x.label = need(o, "label", "string", where)
    local fn = need(o, "run", "function", where)
    x.run = function()
        call(x, "run()", nil, fn)
        V3.Fire("EXTERNAL_CHANGED")
    end
end
function TYPES.note(x, o, where)
    if type(o.text) == "function" then
        local fn = o.text
        x.text = function()
            local ok, text = call(x, "text()", expect("string"), fn)
            return ok and text or ""
        end
    elseif x.text == nil then
        wrong(where .. "text", "string or function expected, got nil")
    end
end

local function option(o, where, addon)
    if type(o) ~= "table" then wrong(where, "table expected, got " .. type(o)) end
    where = where .. "."
    local make = TYPES[need(o, "type", "string", where)]
    if not make then wrong(where .. "type", "\"" .. o.type .. "\" is none of switch, select, range, button, note") end
    local x = { type = o.type, bad = {}, words = addon }
    x.name = (o.type ~= "note" or o.title ~= nil) and title(o, where) or nil
    if type(o.text) ~= "function" or o.type ~= "note" then x.text = need(o, "text", "string", where, true) end
    make(x, o, where)
    local enabled = need(o, "enabled", "function", where, true)

    x.dep = function()
        if enabled then
            local ok, on = call(x, "enabled()", nil, enabled)
            if ok and not on then return false end
        end
        return not x.bad["get()"]
    end
    x.tag = function()
        x.dep()
        if type(x.text) == "function" then x.text() end
        if next(x.bad) then return V3.L["Error in this module"] end
    end
    return x
end

local function read(addon, page)
    local problem = Foreign.Check(addon)
    if problem then error({ problem }, 0) end
    local there = External.Page(addon)
    if there and not there.auto then wrong("addon", "\"" .. addon .. "\" has a page already") end
    if type(page) ~= "table" then wrong("page", "table expected, got " .. type(page)) end
    if page.icon ~= nil and type(page.icon) ~= "string" and type(page.icon) ~= "number" then wrong("icon", "path or file ID expected, got " .. type(page.icon)) end
    local p = { key = "external:" .. addon, addon = addon, source = source, icon = "nav-modules", texture = page.icon,
        name = title(page, ""), text = need(page, "text", "string", "", true), groups = {} }
    local groups = {}
    for i, g in ipairs(array(page, "groups", "")) do
        local where = ("groups[%d]"):format(i)
        if type(g) ~= "table" then wrong(where, "table expected, got " .. type(g)) end
        local group = { name = title(g, where .. "."), options = {} }
        for k, o in ipairs(array(g, "options", where .. ".")) do
            group.options[k] = option(o, ("%s.options[%d]"):format(where, k), addon)
        end
        groups[i] = group
    end
    return p, groups
end

local OURS = {
    Get = function(x) return x.read() end,
    Set = function(x, v) x.write(v) end,
    IsChanged = function() return false end,
    Reset = function() end,
    Text = function(t)
        if type(t) == "function" then return t() end
        return t and V3.L[t] or ""
    end,
}

local function permission(addon)
    local may = { type = "switch", name = "May put players on the blacklist",
        text = "It can only add: who is on one of your lists stays as they are. New entries start private.",
        read = function() return Foreign.May(addon) == true end,
        write = function(on) Foreign.SetMay(addon, on) end }
    may.set = may
    local back = { type = "button", name = "Last added", label = "Take back...",
        text = function()
            local n, at = Foreign.Last(addon)
            return n > 0 and V3.L["Players: %d, on %s."]:format(n, V3.FormatDate(at)) or ""
        end,
        shown = function() return Foreign.Last(addon) > 0 end,
        run = function()
            local L, n = V3.L, Foreign.Last(addon)
            V3.UI:Confirm({ id = "foreignBack", title = L["Last added"], danger = true, yes = L["Take back"],
                text = L["Take what %s added last off your blacklist again (players: %d)? What you changed since then stays."]:format(Foreign.Title(addon), n),
                onYes = function() V3.Main:Say(L["Taken off the blacklist again: %d"]:format(Foreign.TakeBack(addon))) end })
        end }
    return { name = "Blacklist", order = 10000, source = OURS, options = { may, back },
        shown = function() return Foreign.May(addon) ~= nil or Foreign.Last(addon) > 0 end }
end

function External.Page(addon) return type(addon) == "string" and Options.Page("external:" .. addon) or nil end

local function place(p, groups)
    local function name(q) return V3.Names.Lower(q.name) .. "\n" .. q.addon end
    local at = #Options.pages + 1
    while at > 1 and Options.pages[at - 1].addon and name(p) < name(Options.pages[at - 1]) do at = at - 1 end
    table.insert(Options.pages, at, p)
    for _, g in ipairs(groups) do Options.AddGroup(p.key, g) end
    Options.AddGroup(p.key, permission(p.addon))
end

function External.Register(addon, page)
    local ok, p, groups = pcall(read, addon, page)
    if not ok then
        if type(p) == "table" then return nil, p[1] end
        V3.Error(p)
        return nil, "error in NBK"
    end
    Foreign.SetTitle(addon, p.name)
    local there = External.Page(addon)
    if there then
        for i, q in ipairs(Options.pages) do if q == there then table.remove(Options.pages, i) break end end
    end
    place(p, groups)
    V3.Fire("EXTERNAL_CHANGED")
    return true
end

function External.Refresh(addon)
    if not External.Page(addon) then return nil, "no page" end
    if inside == 0 then V3.Fire("EXTERNAL_CHANGED") end
    return true
end

function External.Open(addon)
    local p = External.Page(addon)
    if not p then return nil, "no page" end
    if not V3.db then return nil, "not ready" end
    V3.OpenSettings(p.key)
    return true
end

External.Meta = Foreign.Meta

local function complete()
    for _, addon in ipairs(Foreign.Known()) do
        if not External.Page(addon) and not Foreign.Check(addon) then
            place({ key = "external:" .. addon, addon = addon, auto = true, source = source, icon = "nav-modules", name = Foreign.Title(addon), groups = {} }, {})
        end
    end
end
V3.AtLogin(function() complete() end)
V3.On("FOREIGN_CHANGED", function()
    complete()
    V3.Fire("EXTERNAL_CHANGED")
end)
