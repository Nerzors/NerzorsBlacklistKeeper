local _, V3 = ...
local ui, Options, S = V3.UI, V3.Options, V3.Settings

local Win = { page = "start", query = "" }
V3.SettingsWindow = Win

local WIDTH, HEIGHT, NAV, CW = 820, 640, 212, 556
local PAD, FOOT = 16, 50

local f, child
local rows = {}
Win.rows = rows

local function expert() return S.Get("look.expert") end

local function color(key)
    local c = ui:Theme()[key]
    return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255)
end

local function mark(text)
    if text:find("|", 1, true) then return text end
    local hex = color("accent")
    for word in Win.query:gmatch("[^%s\"]+") do
        local a, b = text:lower():find(word:lower(), 1, true)
        if a then text = text:sub(1, a - 1) .. hex .. text:sub(a, b) .. "|r" .. text:sub(b + 1) end
    end
    return text
end

local function percent(x, v)
    if x.format then return x.format(v) end
    if x.unit == "%" then return ("%d %%"):format(math.floor(v * 100 + 0.5)) end
    return ("%g"):format(v)
end

local function buildRow(x)
    local L, from = V3.L, Options.Source(x)
    local r = CreateFrame("Frame", nil, child)
    r.bg = ui:Fill(r, "BACKGROUND", "panel"); r.bg:SetAllPoints()
    r.dot = ui:Fill(r, "ARTWORK", "accent"); r.dot:SetSize(6, 6)
    r.name = ui:Text(r, "", 13, "text")
    r.text = ui:Text(r, "", 12, "muted")
    local function set(v)
        if x.onChange then x.onChange(v) end
        from.Set(x.set, v)
    end
    if x.type == "switch" then
        r.control = ui:Switch(r, { onToggle = set })
        function r.update() r.control:Set(from.Get(x.set)) end
    elseif x.type == "select" then
        r.control = ui:Dropdown(r, { width = 180, options = function() return Options.Choices(x) end, onSelect = set })
        function r.update() r.control:Set(from.Get(x.set)) end
    elseif x.type == "range" then
        r.control = ui:Slider(r, { min = x.min, max = x.max, step = x.step, width = 130, format = function(v) return percent(x, v) end, onDone = set })
        r.right = 58
        if x.format then r.control.text:SetWidth(54); r.control.text:SetWordWrap(false) end
        function r.update() r.control:Set(from.Get(x.set)) end
    elseif x.type == "module" then
        r.control = ui:Switch(r, { onToggle = function(on) V3.Modules.Set(x.module, on) end })
        function r.update() r.control:Set(V3.Modules.On(x.module)) end
    elseif x.type == "button" then
        r.control = ui:Button(r, { text = from.Text(x.label), style = x.danger and "danger" or nil, onClick = function() x.run() end })
    elseif x.type == "flags" then
        r.chips = {}
        for i, fl in ipairs(x.flags) do
            r.chips[i] = ui:Button(r, { text = from.Text(fl[2]), style = "chip", height = 24, onClick = function() from.Set(fl[1], not from.Get(fl[1])) end })
            r.chips[i].flag = fl
        end
        function r.update() for _, c in ipairs(r.chips) do c:Select(from.Get(c.flag[1])) end end
    elseif x.type == "list" then
        r.items = {}
        local function add()
            local t = r.input:Get():match("^%s*(.-)%s*$")
            local list = from.Get(x.set)
            for _, v in ipairs(list) do if v == V3.Reasons.Key(t) or V3.Reasons.Text(v) == t then t = "" end end
            r.input:Set("")
            if t == "" then return end
            list[#list + 1] = V3.Reasons.Key(t)
            from.Set(x.set, list)
        end
        r.input = ui:Input(r, { hint = from.Text(x.hint), onEnter = add, max = 100 })
        r.input:SetWidth(220)
        r.add = ui:Button(r, { text = L["Add"], onClick = add })
        function r.update()
            local list = from.Get(x.set)
            for i, v in ipairs(list) do
                local b = r.items[i]
                if not b then
                    b = ui:Button(r, { text = "", style = "chip", height = 24, tip = L["Click to remove"], onClick = function(s)
                        local now = from.Get(x.set)
                        table.remove(now, s.index)
                        from.Set(x.set, now)
                    end })
                    r.items[i] = b
                end
                b.index = i
                b:Label(V3.Reasons.Text(v) .. "  ×")
                b:Select(true)
            end
            for i = #list + 1, #r.items do r.items[i]:Hide() end
        end
    end

    r.block = CreateFrame("Frame", nil, r)
    r.block:SetAllPoints()
    r.block:SetFrameLevel(r:GetFrameLevel() + 20)
    r.block:EnableMouse(true)
    r.block:Hide()
    return r
end

local function drawRow(x, y, indent)
    local from = Options.Source(x)
    local r = rows[x]
    if not r then r = buildRow(x); rows[x] = r end
    local left = indent and 20 or 0
    local width = CW - left
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", left, -y); r:SetWidth(width)
    r:Show()
    if r.update then r.update() end

    local changed = Options.Changed(x)
    r.dot:SetShown(changed)
    local tx = changed and 24 or 12
    local used = 24
    if r.control then used = used + r.control:GetWidth() + (r.right or 0) end
    local tw = width - tx - used
    local tag = x.tag and x.tag()
    r.name:SetWidth(tw); r.name:SetText(mark(from.Text(x.name)) .. (tag and "  " .. color("muted") .. from.Text(tag) .. "|r" or ""))
    r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", tx, -10)
    r.dot:ClearAllPoints(); r.dot:SetPoint("TOPLEFT", 12, -15)
    local nameH = x.name and math.ceil(ui:TextHeight(r.name)) or 0
    r.name:SetShown(x.name ~= nil)
    local h = 10 + nameH
    local has = x.text ~= nil and x.text ~= ""
    r.text:SetShown(has)
    if has then
        r.text:SetWidth(tw); r.text:SetText(mark(from.Text(x.text)))
        local gap = x.name and 4 or 0
        r.text:ClearAllPoints(); r.text:SetPoint("TOPLEFT", tx, -h - gap)
        h = h + gap + math.ceil(ui:TextHeight(r.text))
    end
    h = h + 10
    if r.control then
        h = math.max(h, 40)
        r.control:ClearAllPoints(); r.control:SetPoint("RIGHT", -12 - (r.right or 0), 0)
        if not has and nameH < 20 then
            r.name:ClearAllPoints(); r.name:SetPoint("LEFT", tx, 0)
            r.dot:ClearAllPoints(); r.dot:SetPoint("LEFT", 12, 0)
        end
    elseif r.chips then
        local shown = {}
        for _, c in ipairs(r.chips) do
            local on = not c.flag[3] or c.flag[3]()
            c:SetShown(on)
            if on then shown[#shown + 1] = c end
        end
        h = h + ui:Flow(shown, width - 24, 12, h) + 10
    elseif r.items then
        local shown = {}
        for i = 1, #from.Get(x.set) do shown[i] = r.items[i]; shown[i]:Show() end
        if #shown > 0 then h = h + ui:Flow(shown, width - 24, 12, h) + 8 end
        r.input:ClearAllPoints(); r.input:SetPoint("TOPLEFT", 12, -h)
        r.add:ClearAllPoints(); r.add:SetPoint("LEFT", r.input, "RIGHT", 6, 0)
        h = h + 38
    end
    r:SetHeight(h)
    local on = Options.Enabled(x)
    r:SetAlpha(on and 1 or 0.45)
    r.block:SetShown(not on)
    return h + 4
end

local function piece(pool, make)
    pool.n = pool.n + 1
    local p = pool[pool.n]
    if not p then p = make(); pool[pool.n] = p end
    return p
end

local function navButton()
    local side = f.side.child
    local b = CreateFrame("Button", nil, side)
    b:SetSize(NAV - 2 * PAD - 12, 31)
    b.bg = ui:Fill(b, "BACKGROUND", "hover", 0); b.bg:SetAllPoints()
    local _, edges = ui:Border(b, "accent")
    b.image = ui:Image(b, "nav-modules", 20, "accent"); b.image:SetPoint("LEFT", 8, 0)
    b.own = b:CreateTexture(nil, "ARTWORK"); b.own:SetSize(20, 20); b.own:SetPoint("LEFT", 8, 0)
    b.text = ui:Text(b, "", 13, "muted"); b.text:SetPoint("LEFT", 36, 0)

    function b:Page(page)
        if self.page == page then return end
        self.page = page
        self.image:SetShown(not page.texture); self.own:SetShown(page.texture ~= nil)
        if page.texture then self.own:SetTexture(page.texture) else self.image:SetTexture(ui:File(page.icon)) end
        self.text:SetText(Options.Text(page, page.name))
        self.text:SetWordWrap(not page.addon)
        self.text:SetWidth(page.addon and self:GetWidth() - 36 - 6 or 0)
    end
    function b:Look()
        local on = self.on or self.over
        ui:Paint(self.bg, "fill", "hover", on and 1 or 0)
        ui:Paint(self.text, "text", on and "text" or "muted")
        for _, t in ipairs(edges) do t:SetShown(self.on and true or false) end
    end
    b:SetScript("OnEnter", function(s) s.over = true; s:Look() end)
    b:SetScript("OnLeave", function(s) s.over = false; s:Look() end)
    b:SetScript("OnClick", function() ui:CloseMenu(); Win:Open(b.page.key) end)
    b.line = ui:Line(side)
    return b
end

local function build()
    local L = V3.L
    f = ui:Window({ name = "Settings", title = L["Settings"], width = WIDTH, height = HEIGHT, crest = true, key = "settings",
        draw = function() Win:Draw() end })
    f:Place("RIGHT", -20, 0)
    local top = ui:Line(f); top:SetPoint("TOPLEFT", 2, -FOOT); top:SetPoint("TOPRIGHT", -2, -FOOT)
    local foot = ui:Line(f); foot:SetPoint("BOTTOMLEFT", 2, FOOT); foot:SetPoint("BOTTOMRIGHT", -2, FOOT)
    local side = ui:Line(f, nil, nil, 1, true); side:SetPoint("TOPLEFT", NAV, -FOOT - 1); side:SetPoint("BOTTOMLEFT", NAV, FOOT + 1)

    f.search = ui:Input(f, { hint = L["Search..."],
        onText = function(t) Win.query, Win.ask = t:match("^%s*(.-)%s*$"), false; f.scroll:Top(); Win:Draw() end,
        onEscape = function()
            if f.search:Get() == "" then return false end
            f.search:Set(""); Win.query = ""; Win:Draw()
            return true
        end })
    f.search:SetPoint("TOPLEFT", PAD, -64); f.search:SetWidth(NAV - 2 * PAD - 12)
    f.nav = {}

    f.side = ui:Scroll(f)
    f.side:SetPoint("TOPLEFT", PAD, -102); f.side:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", NAV - PAD - 12, FOOT + 6)
    f.external = ui:Text(f.side.child, L["External modules"], 12, "muted"); f.external:Hide()
    f.externalLine = ui:Line(f.side.child); f.externalLine:Hide()

    f.scroll = ui:Scroll(f)
    f.scroll:SetPoint("TOPLEFT", NAV + PAD, -62); f.scroll:SetPoint("BOTTOMRIGHT", -36, FOOT + 8)
    child = f.scroll.child
    child:SetWidth(CW)
    f.title = ui:Text(child, "", 20, "text"); f.title:SetPoint("TOPLEFT")
    f.sub = ui:Text(child, "", 13, "muted"); f.sub:SetPoint("TOPLEFT", 0, -28); f.sub:SetWidth(CW)
    f.reset = ui:Link(child, { text = "", onClick = function() Win.ask = true; Win:Draw() end })
    f.askText = ui:Text(child, "", 13, "muted")
    f.yes = ui:Button(child, { text = L["Yes"], style = "pri", height = 24, onClick = function() Win:ResetPage() end })
    f.no = ui:Button(child, { text = L["No"], height = 24, onClick = function() Win.ask = false; Win:Draw() end })
    f.heads, f.mores, f.starts, f.tiles = { n = 0 }, { n = 0 }, { n = 0 }, { n = 0 }

    f.pending = CreateFrame("Frame", nil, child)
    ui:Fill(f.pending, "BACKGROUND", "panel"):SetAllPoints()
    local edge = ui:Line(f.pending, nil, "accent", 3, true); edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT")
    f.pending:SetSize(CW, 40)
    f.pending.text = ui:Text(f.pending, "", 13, "text"); f.pending.text:SetPoint("LEFT", 14, 0)
    f.pending.discard = ui:Button(f.pending, { text = L["Discard"], height = 26, onClick = function() V3.Modules.Discard() end })
    f.pending.discard:SetPoint("RIGHT", -8, 0)
    f.pending.reload = ui:Button(f.pending, { text = L["Reload now..."], style = "pri", height = 26, onClick = function() V3.AskReload() end })
    f.pending.reload:SetPoint("RIGHT", f.pending.discard, "LEFT", -6, 0)

    f.notice = CreateFrame("Frame", nil, child)
    ui:Fill(f.notice, "BACKGROUND", "panel"):SetAllPoints()
    local mark3 = ui:Line(f.notice, nil, "accent", 3, true); mark3:SetPoint("TOPLEFT"); mark3:SetPoint("BOTTOMLEFT")
    f.notice.text = ui:Text(f.notice, "", 13, "text"); f.notice.text:SetPoint("TOPLEFT", 14, -10); f.notice.text:SetWidth(CW - 28)
    f.notice.from = ui:Text(f.notice, "", 12, "muted"); f.notice.from:SetWidth(CW - 28)
    f.notice:Hide()

    f.expert = ui:Switch(f, { onToggle = function(on) S.Set("look.expert", on) end })
    f.expert:SetPoint("BOTTOMLEFT", 26, 16)
    f.expertText = ui:Text(f, L["Expert options"], 13, "muted"); f.expertText:SetPoint("LEFT", f.expert, "RIGHT", 8, 0)
    f.status = ui:Text(f, L["Changes are saved at once."], 12, "muted", "RIGHT"); f.status:SetPoint("BOTTOMRIGHT", -46, 20)
    Win.frame = f
end

function Win:Open(key)
    if not f then build() end
    if key then
        self.page, self.query, self.ask, self.reveal = key, "", false, true
        f.search:Set("")
        f.scroll:Top()
    end
    if f:IsShown() then self:Draw() else f:Show() end
end
function Win:Toggle()
    if f and f:IsShown() then f:Hide() else self:Open() end
end
function V3.OpenSettings(key) Win:Open(key) end

function Win:ResetPage()
    self.ask = false
    for _, x in ipairs(Options.All()) do
        if x.page.key == self.page and Options.Exists(x) then Options.Reset(x) end
    end
    V3.Main:Say(V3.L["Page reset."])
    self:Draw()
end

local function head(y, text, link, fn)
    local h = piece(f.heads, function()
        local t = { label = ui:Text(child, "", 14, "accent"), line = ui:Line(child) }
        t.link = ui:Link(child, { text = "", onClick = function() t.fn() end })
        return t
    end)
    h.label:SetText(text)
    h.label:ClearAllPoints(); h.label:SetPoint("TOPLEFT", 0, -y); h.label:Show()
    h.line:ClearAllPoints(); h.line:SetPoint("TOPLEFT", 0, -y - 21); h.line:SetWidth(CW); h.line:Show()
    h.fn = fn
    h.link:SetShown(link ~= nil)
    if link then
        h.link:Label(link)
        h.link:ClearAllPoints(); h.link:SetPoint("TOPRIGHT", child, "TOPLEFT", CW, 1 - y)
    end
    return 27
end

local function shownIn(group)
    local t, hidden = {}, 0
    for _, x in ipairs(group.options) do
        if Options.Exists(x) then
            if x.exp and not expert() then hidden = hidden + 1 else t[#t + 1] = x end
        end
    end
    return t, hidden
end

local function drawGroup(y, group)
    local list, hidden = shownIn(group)
    if #list + hidden == 0 then return y end
    y = y + head(y, Options.Text(group, group.name))
    for _, x in ipairs(list) do
        local d = type(x.dep) == "string" and x.dep:sub(1, 1) ~= "!"
        y = y + drawRow(x, y, d)
    end
    if hidden > 0 then
        local m = piece(f.mores, function() return ui:Link(child, { text = "", onClick = function() S.Set("look.expert", true) end }) end)
        m:Label(V3.L["Show %d more for experts"]:format(hidden))
        m:ClearAllPoints(); m:SetPoint("TOPLEFT", 0, -y - 4); m:Show()
        y = y + 26
    end
    return y + 14
end

local function summary()
    local L = V3.L
    local warn = {}
    for _, w in ipairs({ { "warn.popup", "As a window" }, { "warn.chat", "In the chat" }, { "warn.sound", "With a sound" } }) do
        if S.Get(w[1]) then warn[#warn + 1] = L[w[2]] end
    end
    local theme = V3.THEMES[V3.ThemeKey()].label
    return {
        { "Warning in the group", not S.Get("warn.group") and L["Off"] or #warn > 0 and table.concat(warn, ", ") or L["Silent"], "warn" },
        { "Mute new entries", S.Get("mute.new") and L["On"] or L["Off"], "chat" },
        { "When you ignore someone", S.Get("ignore.autoImport") and L["Always take over"] or S.Get("ignore.ask") and L["Ask"] or L["Nothing"], "ignore" },
        { "Blacklist in the tooltip", S.Get("tooltip.enabled") and L["On"] or L["Off"], "tip" },
        { "Theme", theme, "look" },

        { "Introduction", L["Modules and the most important settings in five steps"], nil, "Start again", function() V3.Intro.Start("again") end },

        { "Tour", L["Where you find what, in five stops"], nil, "Start the tour", function() V3.Tour.Start() end },

        { "What's new?", L["What changed with each version"], nil, "Show", function() V3.News.Open() end },
    }
end

local function drawStart(y)
    local L = V3.L
    y = y + head(y, L["How NBK is set up"])
    for _, l in ipairs(summary()) do
        local r = piece(f.starts, function()
            local t = CreateFrame("Frame", nil, child)
            ui:Fill(t, "BACKGROUND", "panel"):SetAllPoints()
            t.name = ui:Text(t, "", 13, "text"); t.name:SetPoint("TOPLEFT", 12, -10); t.name:SetWidth(206)
            t.value = ui:Text(t, "", 13, "muted"); t.value:SetPoint("TOPLEFT", 232, -10); t.value:SetWidth(240)
            t.link = ui:Link(t, { text = L["Change"], onClick = function() if t.run then t.run() else Win:Open(t.page) end end }); t.link:SetPoint("TOPRIGHT", -10, -8)
            return t
        end)
        r.name:SetText(L[l[1]]); r.value:SetText(l[2]); r.page, r.run = l[3], l[5]
        r.link:Label(L[l[4] or "Change"])

        r.value:SetWidth(math.min(240, CW - 232 - r.link:GetWidth() - 20))
        local h = math.max(34, math.ceil(math.max(ui:TextHeight(r.value), ui:TextHeight(r.name))) + 20)
        r:SetSize(CW, h)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:Show()
        y = y + h + 4
    end
    return y
end

local TILE_GAP, TILE_TEXT = 10, 48
local function drawModules(y)
    local L, M = V3.L, V3.Modules
    local w = (CW - TILE_GAP) / 2
    local list = {}
    for i, m in ipairs(M.LIST) do
        local t = piece(f.tiles, function()
            local p = CreateFrame("Frame", nil, child)
            ui:Fill(p, "BACKGROUND", "panel"):SetAllPoints()
            p.border, p.edges = ui:Border(p, "line")
            p.image = ui:Image(p, "nav-home", 26, "accent"); p.image:SetPoint("TOPLEFT", 12, -12)
            p.name = ui:Text(p, "", 14, "text"); p.name:SetPoint("TOPLEFT", TILE_TEXT, -10)
            p.what = ui:Text(p, "", 12, "muted"); p.what:SetPoint("TOPLEFT", p.name, "BOTTOMLEFT", 0, -4)
            p.link = ui:Link(p, { text = L["Settings"], onClick = function() Win:Open(p.m.page) end })
            p.note = ui:Text(p, "", 12, "muted")
            p.switch = ui:Switch(p, { onToggle = function(on) M.Set(p.m, on) end }); p.switch:SetPoint("TOPRIGHT", -12, -14)
            return p
        end)
        list[i] = t
        t.m = m
        local there, on, pending = M.Installed(m), M.On(m), M.On(m) ~= M.Loaded(m)
        t.image:SetTexture(ui:File(m.icon))
        t.name:SetText(L[m.name]); t.name:SetWidth(w - TILE_TEXT - 64)
        t.what:SetWidth(w - TILE_TEXT - 64)
        t.what:SetText(pending and L[on and "On after reloading" or "Off after reloading"] or L[m.text])
        ui:Paint(t.what, "text", pending and "accent" or "muted")
        t.switch:SetShown(there); t.switch:Set(on)
        t.border(on and "accent" or "line")
        t:SetAlpha(there and 1 or 0.45)

        local why = not there and (m.retail and V3.flavor ~= "retail" and L["Only on Retail"] or L["Not installed"])
        t.note:SetShown(why ~= false); t.note:SetText(why or "")
        t.link:SetShown(M.Loaded(m))
        t.h = 10 + math.ceil(ui:TextHeight(t.name)) + 4 + math.ceil(ui:TextHeight(t.what)) + 8 + 18 + 8
    end
    for i = 1, #list, 2 do
        local a, b = list[i], list[i + 1]
        local h = math.max(98, a.h, b and b.h or 0)
        for k, t in ipairs({ a, b }) do
            t:SetSize(w, h)
            t:ClearAllPoints(); t:SetPoint("TOPLEFT", (k - 1) * (w + TILE_GAP), -y); t:Show()
            for _, x in ipairs({ t.link, t.note }) do x:ClearAllPoints(); x:SetPoint("BOTTOMLEFT", TILE_TEXT, 8) end
        end
        y = y + h + TILE_GAP
    end
    return y
end

local function drawSearch(y)
    local L = V3.L
    local hits = Options.Search(Win.query)
    f.title:SetText(#hits == 0 and L["Nothing found"] or #hits == 1 and L["1 hit"] or L["%d hits"]:format(#hits))
    f.sub:SetText(#hits == 0 and L["Try another word, for example \"sound\" or \"column\"."] or L["for \"%s\""]:format(Win.query))
    local last
    for _, x in ipairs(hits) do
        if x.group ~= last then
            if last then y = y + 12 end
            last = x.group
            local p = x.page
            y = y + head(y, Options.Text(p, p.name) .. " › " .. Options.Text(p, x.group.name), L["Go to the page"], function() Win:Open(p.key) end)
        end
        y = y + drawRow(x, y)
    end
    return y
end

local function has(p)
    if p.key == "start" then return true end
    for _, g in ipairs(p.groups) do
        local list, hidden = shownIn(g)
        if #list + hidden > 0 then return true end
    end
    return false
end

local function drawNotice(y, page)
    local L, n = V3.L, f.notice
    n.text:SetText(L["%s is an external module. It was not made by the NBK team, so we can't give support for it."]:format(Options.Text(page, page.name)))
    local from, author, version = {}, V3.External.Meta(page.addon, "Author"), V3.External.Meta(page.addon, "Version")
    if author then from[1] = L["Author: %s"]:format(author) end
    if version then from[#from + 1] = L["Version %s"]:format(version) end
    n.from:SetText(table.concat(from, "  ·  ")); n.from:SetShown(#from > 0)
    local h = 10 + math.ceil(ui:TextHeight(n.text))
    if #from > 0 then
        n.from:ClearAllPoints(); n.from:SetPoint("TOPLEFT", 14, -h - 4)
        h = h + 4 + math.ceil(ui:TextHeight(n.from))
    end
    n:SetSize(CW, h + 10)
    n:ClearAllPoints(); n:SetPoint("TOPLEFT", 0, -y); n:Show()
    return y + h + 10 + 14
end

local function drawSide(current)
    local y, heading = 2, false
    for i, p in ipairs(Options.pages) do
        local b = f.nav[i] or navButton()
        f.nav[i] = b
        b:Page(p)
        local on = has(p)
        b:SetShown(on)
        b.line:Hide()
        if on then
            if p.addon and not heading then
                heading = true
                f.externalLine:ClearAllPoints(); f.externalLine:SetPoint("TOPLEFT", 0, -y - 3); f.externalLine:SetWidth(NAV - 2 * PAD - 12)
                f.external:ClearAllPoints(); f.external:SetPoint("TOPLEFT", 8, -y - 12)
                y = y + 32
            end
            b.on = p == current
            b:Look()
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y)
            if b.on then b.at = y end
            y = y + 34
            if p.line then
                b.line:ClearAllPoints(); b.line:SetPoint("TOPLEFT", 0, -y - 3); b.line:SetWidth(NAV - 2 * PAD - 12); b.line:Show()
                y = y + 9
            end
        end
    end
    f.external:SetShown(heading); f.externalLine:SetShown(heading)
    f.side:Fit(y)

    if Win.reveal and current then
        for _, b in ipairs(f.nav) do
            if b.on then
                local top, view = f.side.bar:GetValue() or 0, f.side:GetHeight() or 0
                if b.at < top then f.side.bar:SetValue(b.at - 2) elseif b.at + 34 > top + view then f.side.bar:SetValue(b.at + 34 - view) end
            end
        end
    end
    Win.reveal = nil
end

function Win:Draw()
    if not f or not f:IsShown() then return end
    local L = V3.L
    local current = Options.Page(self.page)
    if not current or not has(current) then current = Options.pages[1]; self.page = current.key end
    local searching = self.query ~= ""

    local y
    drawSide(not searching and current or nil)

    for _, r in pairs(rows) do r:Hide() end
    for _, pool in ipairs({ f.heads, f.mores, f.starts, f.tiles }) do pool.n = 0 end
    f.reset:Hide(); f.askText:Hide(); f.yes:Hide(); f.no:Hide(); f.pending:Hide(); f.notice:Hide()
    if searching then
        y = drawSearch(60)
    else
        f.title:SetText(Options.Text(current, current.name)); f.sub:SetText(Options.Text(current, current.text))
        local n = 0
        for _, x in ipairs(Options.All()) do
            if x.page == current and Options.Exists(x) and Options.Changed(x) then n = n + 1 end
        end
        if n == 0 then self.ask = false end
        if self.ask then
            f.no:ClearAllPoints(); f.no:SetPoint("TOPRIGHT", child, "TOPLEFT", CW, 0); f.no:Show()
            f.yes:ClearAllPoints(); f.yes:SetPoint("RIGHT", f.no, "LEFT", -6, 0); f.yes:Show()
            f.askText:SetText(L["Set %d to their default?"]:format(n))
            f.askText:ClearAllPoints(); f.askText:SetPoint("RIGHT", f.yes, "LEFT", -10, 0); f.askText:Show()
        elseif n > 0 then
            f.reset:Label(L["Reset page (%d changed)"]:format(n))
            f.reset:ClearAllPoints(); f.reset:SetPoint("TOPRIGHT", child, "TOPLEFT", CW, -3); f.reset:Show()
        end
        y = 28 + math.ceil(ui:TextHeight(f.sub)) + 18
        if current.key == "start" then y = drawStart(y) end
        if current.addon then y = drawNotice(y, current) end
        local n2 = current.key == "modules" and V3.Modules.Pending() or 0
        f.pending:SetShown(n2 > 0)
        if n2 > 0 then
            f.pending.text:SetText(n2 == 1 and L["1 change counts after reloading."] or L["%d changes count after reloading."]:format(n2))
            f.pending.text:SetWidth(CW - 14 - 8 - f.pending.discard:GetWidth() - 6 - f.pending.reload:GetWidth() - 12)
            f.pending:ClearAllPoints(); f.pending:SetPoint("TOPLEFT", 0, -y)
            y = y + 40 + 14
        end
        if current.key == "modules" then y = drawModules(y)
        else for _, g in ipairs(current.groups) do y = drawGroup(y, g) end end
    end
    for _, pool in ipairs({ f.heads, f.mores, f.starts, f.tiles }) do
        for i = pool.n + 1, #pool do
            local p = pool[i]
            if p.label then p.label:Hide(); p.line:Hide(); p.link:Hide() else p:Hide() end
        end
    end
    f.scroll:Fit(y)
    f.expert:Set(expert())
end

for _, event in ipairs({ "SETTING_CHANGED", "MODULES_CHANGED", "EXTERNAL_CHANGED" }) do
    V3.On(event, function() if f and f:IsShown() then Win:Draw() end end)
end
