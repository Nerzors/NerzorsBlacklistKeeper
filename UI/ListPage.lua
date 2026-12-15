local _, V3 = ...
local ui, Main, Search, Actions = V3.UI, V3.Main, V3.Search, V3.Actions
local Lib = LibStub("NerzorsUILib-2.0")

local PAD, ROW, BOX, ICON = 18, 28, 30, 24
local MIN_REST = 120

local SHEET = {}
do
    local names = { { "WARRIOR", "MAGE", "ROGUE", "DRUID", "EVOKER" }, { "HUNTER", "SHAMAN", "PRIEST", "WARLOCK" }, { "PALADIN", "DEATHKNIGHT", "MONK", "DEMONHUNTER" } }
    for y, line in ipairs(names) do
        for x, class in ipairs(line) do SHEET[class] = { (x - 1) / 8, x / 8, (y - 1) / 4, y / 4 } end
    end
end

function V3.ClassIcon(parent, size)
    local t = Lib.NoSnap(parent:CreateTexture(nil, "ARTWORK"))
    t:SetSize(size, size)
    function t:Class(class)
        local c = class and SHEET[class]
        if c then
            self:SetTexture("Interface\\AddOns\\" .. V3.name .. "\\Media\\Classes\\" .. V3.Settings.Get("list.iconStyle") .. ".tga")
            self:SetTexCoord(c[1], c[2], c[3], c[4])
        end
        self:SetShown(c ~= nil)
        return c ~= nil
    end
    return t
end

local function hint(parent, size, image)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.image = ui:Image(b, image, size - 3, "muted"); b.image:SetPoint("CENTER")
    b:SetScript("OnEnter", function(s) parent.over = true; parent:Look(); ui:ShowTip(s, s.tip) end)
    b:SetScript("OnLeave", function() parent.over = false; parent:Look(); ui:HideTip() end)
    b:SetScript("OnHide", function(s) if ui.tip and ui.tip.owner == s then ui:HideTip() end end)

    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, mouse) parent:Do(mouse) end)
    return b
end

local function makeRow(view, list)
    local spec = view.spec
    local r = CreateFrame("Button", nil, list)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.bg = ui:Fill(r, "BACKGROUND", "panel", 0); r.bg:SetAllPoints()
    r.mark = ui:Line(r, nil, "accent", 3, true); r.mark:SetPoint("TOPLEFT"); r.mark:SetPoint("BOTTOMLEFT")
    r.box = ui:Check(r, { onToggle = function() r:Do("LeftButton") end }); r.box:SetPoint("LEFT", 6, 0)
    r.class = V3.ClassIcon(r, 18)
    r.cells, r.icons, r.notes, r.acts = {}, {}, {}, {}
    for i, a in ipairs(spec.rows or {}) do
        local b = ui:Icon(r, { image = "close", size = 22, onClick = function() if r.item then a.onClick(r.item.key, r.item.entry) end end })
        b:SetPoint("RIGHT", -4 - (#spec.rows - i) * ICON, 0)
        b:HookScript("OnEnter", function() r.over = true; r:Look() end)
        b:HookScript("OnLeave", function() r.over = false; r:Look() end)
        r.acts[i] = b
    end
    function r:Look()
        local current = view.picked or Main.selected
        local lit = self.over or (self.item and current == self.item.key)
        ui:Paint(self.bg, "fill", lit and "hover" or "panel", lit and 1 or (self.index or 0) % 2 == 0 and 1 or 0)
        self.mark:SetShown(self.item ~= nil and current == self.item.key)
    end
    function r:Do(mouse)
        ui:CloseMenu()
        local item = self.item
        if not item then return end
        if mouse == "RightButton" then
            if spec.menu then spec.menu(item.key, item.entry) else Actions.Menu(item.key, item.entry) end
            return
        end
        view:Click(item.key, item.entry)
    end
    r:SetScript("OnEnter", function(s) s.over = true; s:Look() end)
    r:SetScript("OnLeave", function(s) s.over = false; s:Look() end)
    r:SetScript("OnClick", function(s, mouse) s:Do(mouse) end)
    return r
end

local function cell(r, i)
    if not r.cells[i] then
        r.cells[i] = ui:Text(r, "", 13, "text")
        r.cells[i]:SetWordWrap(false)
    end
    return r.cells[i]
end

local function fillRow(view, r, item)
    local entry, key = item.entry, item.key
    r.box:SetShown(view.pick); r.box:Set(view.sel:Has(key))
    r.class:Hide()
    for _, n in pairs(r.notes) do n:Hide() end
    for _, n in ipairs(r.icons) do n:Hide() end
    local used = 0
    for i, col in ipairs(view.cols) do
        local c, t = col.c, cell(r, i)
        local x, room = col.x, col.w - 8
        if c.class and V3.Settings.Get("list.class") == "icon" then
            if r.class:Class(entry.class) then r.class:ClearAllPoints(); r.class:SetPoint("LEFT", x, 0) end
            x, room = x + 23, room - 23
        end
        local note = c.note and c.note(entry)
        local icons = c.icons and c.icons(entry, key) or {}
        local extra = (note and 22 or 0) + #icons * 18
        t:ClearAllPoints(); t:SetPoint("LEFT", x, 0)
        t:SetText(c.cell(entry, key))
        t:SetWidth(0)
        local w = math.max(10, math.min(math.ceil(ui:TextWidth(t)) + 1, room - extra))
        t:SetWidth(extra > 0 and w or math.max(10, room))
        ui:Paint(t, "text", i == 1 and "text" or "muted")
        t:Show()
        x = x + w + 4
        for _, ic in ipairs(icons) do
            used = used + 1
            local b = r.icons[used] or hint(r, 17, ic[1])
            r.icons[used] = b
            b.image:SetTexture(ui:File(ic[1])); ui:Paint(b.image, "tint", ic[3] or "muted")
            b.tip = ic[2]
            b:ClearAllPoints(); b:SetPoint("LEFT", x, 0); b:Show()
            x = x + 18
        end
        if note then
            local b = r.notes[i] or hint(r, 18, "act-note")
            r.notes[i] = b
            b.tip = V3.Names.Note(note)
            b:ClearAllPoints(); b:SetPoint("LEFT", x, 0); b:Show()
        end
    end
    for i = #view.cols + 1, #r.cells do r.cells[i]:Hide() end
    for i, a in ipairs(view.spec.rows or {}) do
        local b = r.acts[i]
        b:SetShown(not view.pick and (not a.shown or a.shown(entry)))
        b:Set(a.image(entry)); b.tip = a.tip(entry)
    end
    r.over = r:IsMouseOver() and true or false
    r:Look()
end

local function fitted(view, c)
    if not c.fit then return c.width end
    local widest = 0
    for text in pairs(view.texts[c.key] or {}) do
        view.ruler:SetText(text)
        widest = math.max(widest, ui:TextWidth(view.ruler))
    end
    return math.max(c.fit[1], math.min(c.fit[2], math.ceil(widest) + 12))
end

local function layout(view, width)
    local out, fixed, rest, dropped = {}, 0, 0, 0
    for _, c in ipairs(view.spec.columns) do
        if not c.show or c.show() then
            local w = fitted(view, c)
            out[#out + 1] = { c = c, w = w }
            if w then fixed = fixed + w else rest = rest + 1 end
        end
    end
    local x = view.pick and BOX or 8
    local room = width - 2 * PAD - x - 14 - (view.pick and 0 or #(view.spec.rows or {}) * ICON + 8)
    while room - fixed < MIN_REST * rest do
        local worst
        for i, col in ipairs(out) do
            if col.c.drop and (not worst or col.c.drop > out[worst].c.drop) then worst = i end
        end
        if not worst then break end

        if out[worst].w then fixed = fixed - out[worst].w else rest = rest - 1 end
        dropped = dropped + 1
        table.remove(out, worst)
    end
    for _, col in ipairs(out) do
        col.w = col.w or math.max(90, (room - fixed) / rest)
        col.x = x
        x = x + col.w
    end
    return out, dropped
end

local function sortOf(spec)
    local all = V3.db and V3.db.state.sort
    local s = type(all) == "table" and all[spec.key]
    if type(s) == "table" then
        for _, c in ipairs(spec.columns) do
            if c.key == s.key and c.sort then return c.key, s.desc == true end
        end
    end
    return spec.sort[1], spec.sort[2]
end

local function build(view)
    local spec = view.spec
    view.title = ui:Text(view, V3.L[spec.title], 19, "text"); view.title:SetPoint("TOPLEFT", PAD, -12)
    view.count = ui:Text(view, "", 13, "muted"); view.count:SetPoint("BOTTOMLEFT", view.title, "BOTTOMRIGHT", 8, 1); view.count:SetWordWrap(false)
    view.ruler = ui:Text(view, "", 13, "muted"); view.ruler:Hide()

    view.buttons = {}
    for i, b in ipairs(spec.buttons or {}) do
        view.buttons[i] = ui:Button(view, { text = "", onClick = b.onClick })
    end
    view.select = ui:Button(view, { text = "", onClick = function() view:Pick(not view.pick) end })
    view.views = {}
    for i, v in ipairs(spec.views or {}) do
        view.views[i] = ui:Button(view, { text = V3.L[v.text], style = "chip", onClick = function() v.go() end })
    end
    view.chips = {}
    for i, f in ipairs(spec.filters or {}) do
        view.chips[i] = ui:Button(view, { text = V3.L[f.text], style = "chip", onClick = function()
            view.filter = f.key
            view.list.offset = 0
            view:Dirty()
        end })
    end
    view.hint = ui:Text(view, spec.hint and V3.L[spec.hint] or "", 12, "muted")
    view.head = ui:Header(view, { onSort = function(key, desc)
        if type(V3.db.state.sort) ~= "table" then V3.db.state.sort = {} end
        V3.db.state.sort[spec.key] = { key = key, desc = desc }
        view:Dirty()
    end })
    view.list = ui:List(view, { rowHeight = ROW, make = function(l) return makeRow(view, l) end, fill = function(r, item) fillRow(view, r, item) end })
    view.none = ui:Text(view, V3.L["No entry matches this filter."], 13, "muted", "CENTER"); view.none:SetPoint("CENTER")

    local banner = CreateFrame("Frame", nil, view)
    banner:SetHeight(38)
    ui:Fill(banner, "BACKGROUND", "panel"):SetAllPoints()
    local edge = ui:Line(banner, nil, "accent", 3, true); edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT")
    banner.text = ui:Text(banner, "", 13, "text"); banner.text:SetPoint("LEFT", 14, 0); banner.text:SetWordWrap(false)
    banner.acts = {}
    view.banner = banner
    if spec.side then view.side = spec.side.make(view) end

    local e = CreateFrame("Frame", nil, view)
    e:SetSize(380, 160); e:SetPoint("CENTER", 0, 10)
    e.image = ui:Image(e, spec.empty[1], 40, "accent"); e.image:SetPoint("TOP")
    e.title = ui:Text(e, V3.L[spec.empty[2]], 17, "accent", "CENTER"); e.title:SetPoint("TOP", 0, -50)
    e.text = ui:Text(e, "", 13, "muted", "CENTER"); e.text:SetPoint("TOP", 0, -76); e.text:SetWidth(380)
    e.button = ui:Button(e, { text = spec.empty[4] and V3.L[spec.empty[4]] or "", style = "pri", height = 30, onClick = function() spec.empty[5]() end })
    e.button:SetPoint("TOP", e.text, "BOTTOM", 0, -14)
    view.empty = e

    local bar = CreateFrame("Frame", nil, view)
    bar:SetHeight(40); bar:SetPoint("BOTTOMLEFT"); bar:SetPoint("BOTTOMRIGHT")
    ui:Fill(bar, "BACKGROUND", "panel"):SetAllPoints()
    local line = ui:Line(bar, nil, "accent"); line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT")
    bar.count = ui:Text(bar, "", 13, "text"); bar.count:SetPoint("LEFT", PAD, 0)

    bar.all = ui:Button(bar, { text = "", height = 24, small = true, onClick = function()
        local keys = view:Keys()
        if #view.sel:List(keys) == #keys then view.sel:Clear() else view.sel:All(keys) end
        Main:Draw()
    end })
    bar.all:SetPoint("LEFT", bar.count, "RIGHT", 12, 0)
    bar.acts = {}
    view.bar = bar
end

function V3.ListPage(parent, spec)
    local view = CreateFrame("Frame", nil, parent)
    view.spec, view.sel, view.pick, view.dirty, view.items, view.texts = spec, Lib.Selection(), false, true, {}, {}
    view.filter = spec.filters and spec.filters[1].key
    build(view)

    function view:Dirty() self.dirty = true; Main:Later() end
    function view:Keys()
        local t = {}
        for i, item in ipairs(self.items) do t[i] = item.key end
        return t
    end
    function view:Pick(on)
        self.pick = on
        self.sel:Clear()
        Main:Draw()
    end

    function view:Click(key, entry)
        if IsShiftKeyDown() then
            self.pick = true
            self.sel:Range(self:Keys(), key)
        elseif self.pick or IsControlKeyDown() then
            self.pick = true
            self.sel:Toggle(key)
        elseif spec.side then
            self.picked = key
        else
            Main:Select(key, entry)
            return
        end
        Main:Draw()
    end
    function view:Open(o)
        o = o or {}
        self.filter = o.filter or spec.filters and spec.filters[1].key
        self.only = o.only
        self.list.offset = 0
        self.pick, self.all = o.all == true, o.all
        self.sel:Clear()
        self:Dirty()
    end

    local function load(self)
        local list, filter = spec.list(), nil
        for _, f in ipairs(spec.filters or {}) do if f.key == self.filter then filter = f.fn end end
        if self.only then
            local chip, only = filter, self.only.fn
            filter = function(e, key) return only(e, key) and (not chip or chip(e, key)) end
        end
        self.total = 0
        for _ in pairs(list) do self.total = self.total + 1 end
        local key, desc = sortOf(spec)
        local by
        for _, c in ipairs(spec.columns) do if c.key == key then by = c.sort end end
        self.items = Search.List(list, "", { sort = by, desc = desc, filter = filter })
        self.sel:Keep(self:Keys())
        if self.all then self.sel:All(self:Keys()); self.all = nil end
        self.texts = {}
        for _, c in ipairs(spec.columns) do
            if c.fit then
                local t = {}
                for _, item in ipairs(self.items) do t[c.cell(item.entry, item.key)] = true end
                self.texts[c.key] = t
            end
        end
        self.dirty = false
    end

    function view:Draw(width)
        local L = V3.L
        if self.dirty then load(self) end
        local shown, total = #self.items, self.total
        local some = shown > 0
        if total == 0 then self.pick = false end

        local full, R = width, PAD
        local forced = spec.side and spec.side.shown and spec.side.shown(self) or false
        local side = spec.side and (total > 0 or forced)
        if self.side then self.side:SetShown(side) end
        if side then width, R = width - spec.side.width, PAD + spec.side.width end

        local x = -PAD
        local function place(b, text)
            b:SetShown(text ~= nil)
            if not text then return end
            b:Label(text)
            b:ClearAllPoints(); b:SetPoint("TOPRIGHT", x, -9)
            x = x - b:GetWidth() - 8
        end
        for i, b in ipairs(spec.buttons or {}) do
            local button, usable = self.buttons[i], not b.usable or b.usable()
            place(button, b.text())
            button:Usable(usable)
            button.tip = not usable and b.tip and L[b.tip] or nil
        end
        place(self.select, spec.bulk and total > 0 and (self.pick and L["Done"] or L["Select"]) or nil)

        local y, chips = -44, {}
        local views = {}
        for i, v in ipairs(spec.views or {}) do
            local b = self.views[i]
            local on = not v.show or v.show()
            b:SetShown(on)
            if on then b:Select(v.on()); views[#views + 1] = b end
        end
        if #views > 1 then y = y - ui:Flow(views, width - 2 * PAD, PAD, -y) - 8
        else for _, b in ipairs(views) do b:Hide() end end
        for i, f in ipairs(spec.filters or {}) do
            local b = self.chips[i]
            local on = total > 0 and (not f.show or f.show())
            b:SetShown(on)
            if on then b:Select(self.filter == f.key); chips[#chips + 1] = b end
        end
        if #chips > 0 then y = y - ui:Flow(chips, width - 2 * PAD, PAD, -y) - 8 end

        self.hint:SetShown(spec.hint ~= nil and total > 0)
        if self.hint:IsShown() then
            self.hint:SetWidth(width - 2 * PAD)
            self.hint:ClearAllPoints(); self.hint:SetPoint("TOPLEFT", PAD, y + 2)
            y = y - math.ceil(ui:TextHeight(self.hint)) - 4
        end

        local banner, b = self.banner, spec.banner and spec.banner(self)
        if not b and self.only then
            b = { text = self.only.text, acts = { { L["Show all"], function() self:Open() end } } }
        end
        banner:SetShown(b ~= nil)
        if b then
            banner:ClearAllPoints(); banner:SetPoint("TOPLEFT", PAD, y); banner:SetPoint("TOPRIGHT", -R, y)
            local bx = -8
            for i = math.max(#b.acts, #banner.acts), 1, -1 do
                local a, slot = b.acts[i], banner.acts[i]
                if not slot then
                    slot = {}
                    for j, style in ipairs({ false, "danger" }) do
                        slot[j] = ui:Button(banner, { text = "", height = 24, style = style or nil, onClick = function() slot.fn() end })
                    end
                    banner.acts[i] = slot
                end
                slot[1]:Hide(); slot[2]:Hide()
                if a then
                    local button = slot[a[3] and 2 or 1]
                    slot.fn = a[2]
                    button:Label(a[1]); button:ClearAllPoints(); button:SetPoint("RIGHT", bx, 0); button:Show()
                    bx = bx - button:GetWidth() - 6
                end
            end
            banner.text:SetText(b.text)
            banner.text:SetWidth(math.max(10, width - 2 * PAD - 14 + bx - 6))
            y = y - 38 - 8
        end

        local dropped
        self.cols, dropped = layout(self, width)
        local text = shown == total and tostring(total) or L["%d of %d"]:format(shown, total)
        if spec.tail then text = text .. spec.tail() end
        if dropped > 0 then text = text .. ", " .. (dropped == 1 and L["1 column does not fit"] or L["%d columns do not fit"]:format(dropped)) end
        self.count:SetText(text)
        ui:Paint(self.count, "text", spec.color and spec.color() or "muted")

        self.count:SetWidth(0)
        self.count:SetWidth(math.max(10, math.min(ui:TextWidth(self.count) + 2, full + x - PAD - ui:TextWidth(self.title) - 16)))

        local heads = {}
        for i, col in ipairs(self.cols) do heads[i] = { key = col.c.key, text = L[col.c.text], x = col.x, sort = col.c.sort and true or false, desc = col.c.desc } end
        self.head:SetShown(some)
        self.head:ClearAllPoints(); self.head:SetPoint("TOPLEFT", PAD, y); self.head:SetPoint("TOPRIGHT", -R, y)
        self.head:Set(heads, sortOf(spec))
        self.list:SetShown(some)
        self.list:ClearAllPoints(); self.list:SetPoint("TOPLEFT", PAD, y - 25); self.list:SetPoint("BOTTOMRIGHT", -R, self.pick and 44 or 8)
        if side then
            local s = self.side
            s:ClearAllPoints(); s:SetPoint("TOPRIGHT", -PAD, y); s:SetPoint("BOTTOMRIGHT", -PAD, self.pick and 44 or 8)
            s:SetWidth(spec.side.width - 14)
            spec.side.draw(s, spec.side.width - 14)
        end
        self.list:Set(self.items, true)
        if Main.reveal then
            for i, item in ipairs(self.items) do if item.key == Main.reveal then self.list:ScrollTo(i) end end
        end
        self.none:SetShown(total > 0 and not some)
        self.empty:SetShown(total == 0 and not forced)
        local text3 = spec.empty[3]
        self.empty.text:SetText(L[type(text3) == "function" and text3() or text3])
        self.empty.button:SetShown(spec.empty[5] ~= nil)

        local bar = self.bar
        bar:SetShown(self.pick)
        local n = self.sel:Count()
        bar.count:SetText(L["%d selected"]:format(n))
        bar.all:Label(n == shown and some and L["None"] or L["All"])
        local acts, bx = self.pick and n > 0 and spec.bulk() or {}, -PAD
        for i = math.max(#acts, #bar.acts), 1, -1 do
            local a, slot = acts[i], bar.acts[i]
            if not slot then
                slot = {}
                for j, style in ipairs({ false, "danger" }) do
                    slot[j] = ui:Button(bar, { text = "", height = 24, small = true, style = style or nil, onClick = function() slot.fn(self.sel:List(self:Keys())) end })
                end
                bar.acts[i] = slot
            end
            slot[1]:Hide(); slot[2]:Hide()
            if a then
                local b = slot[a[3] and 2 or 1]
                slot.fn = a[2]
                b:Label(a[1]); b:ClearAllPoints(); b:SetPoint("RIGHT", bx, 0); b:Show()
                bx = bx - b:GetWidth() - 6
            end
        end
    end
    return view
end
