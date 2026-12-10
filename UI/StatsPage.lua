local _, V3 = ...
local ui, Main, Stats, Blacklist, S = V3.UI, V3.Main, V3.Stats, V3.Blacklist, V3.Settings

local PAD, WIDE, GAP, TILE = 18, 520, 20, 64

local function on() return S.Get("look.stats") end

local function open(page, text, match) Main:Open(page, { only = { text = text, fn = match } }) end

local function clicked(item)
    local s, L = item.section, V3.L
    if item.key then return Main:Select(item.key) end
    if item.match and s and s.name then open(s.page, ("%s: %s"):format(L[s.name], item.text or item.label), item.match) end
end
local function tip(item) return ("%s: %d"):format(item.text or item.label, item.value) end

local function make(parent)
    local L = V3.L
    local v = CreateFrame("Frame", nil, parent)
    v.dirty = true
    v.title = ui:Text(v, L["Statistics"], 19, "text"); v.title:SetPoint("TOPLEFT", PAD, -12)
    v.scroll = ui:Scroll(v)
    v.scroll:SetPoint("TOPLEFT", PAD, -46); v.scroll:SetPoint("BOTTOMRIGHT", -PAD - 14, 8)
    local c = v.scroll.child
    v.tiles = {}
    for i = 1, 3 do
        v.tiles[i] = ui:Figure(c, i < 3 and { onClick = function(f)
            local t = f.item
            if t.value == 0 then return end
            if i == 1 then Main:Open("blacklist") else open("blacklist", t.label, t.match) end
        end } or nil)
    end
    v.heads, v.charts = {}, {}
    v.none = ui:Text(v, L["No numbers yet. They come with your first entries."], 13, "muted", "CENTER"); v.none:SetPoint("CENTER", 0, 16)
    v.add = ui:Button(v, { text = L["Add player"], style = "pri", height = 30, onClick = function() V3.AddPlayer({}) end })
    v.add:SetPoint("CENTER", 0, -20)

    function v:Open() self.dirty = true; self.scroll:Top() end

    local function chart(s)
        local x = v.charts[s.key]
        if not x or x.kind ~= s.kind then
            if x then x:Hide() end
            x = ui:Chart(c, { kind = s.kind, onClick = clicked, tip = tip })
            v.charts[s.key] = x
        end
        return x
    end

    function v:Draw(width)
        if self.dirty then self.tiles.data, self.sections, self.dirty = Stats.Tiles(), Stats.Sections(), false end
        local w = width - 2 * PAD - 14
        c:SetWidth(w)
        local any = #self.sections > 0
        local y = 0
        local tw = (w - 2 * 12) / 3
        for i, f in ipairs(self.tiles) do
            local t = self.tiles.data[i]
            f.item = t
            f:Set(t.value, t.label)
            f:ClearAllPoints(); f:SetPoint("TOPLEFT", (i - 1) * (tw + 12), 0); f:SetSize(tw, TILE)
            f:SetShown(any)
        end
        if any then y = TILE + 22 end

        local heads, used = 0, {}
        local function section(s, x, top, cw)
            heads = heads + 1
            local head = self.heads[heads] or ui:Text(c, "", 14, "accent")
            self.heads[heads] = head
            head:SetText(L[s.title]); head:ClearAllPoints(); head:SetPoint("TOPLEFT", x, -top); head:Show()
            head:SetWidth(cw); head:SetWordWrap(false)
            for _, item in ipairs(s.items) do item.section = s end
            local ch = chart(s)
            used[ch] = true
            ch:ClearAllPoints(); ch:SetPoint("TOPLEFT", x, -(top + 24))
            local h = ch:Set(s.items, cw)
            ch:Show()
            return top + 24 + h + 18
        end
        local list, i = self.sections, 1
        while list[i] do
            local a, b = list[i], list[i + 1]
            local half = function(s) return s and s.kind == "bars" and not s.wide end
            if half(a) and half(b) and w >= WIDE then
                local cw = math.floor((w - GAP) / 2)
                y = math.max(section(a, 0, y, cw), section(b, cw + GAP, y, cw))
                i = i + 2
            else
                y = section(a, 0, y, w)
                i = i + 1
            end
        end
        for k = heads + 1, #self.heads do self.heads[k]:Hide() end
        for _, ch in pairs(self.charts) do if not used[ch] then ch:Hide() end end
        self.scroll:Fit(y)
        self.none:SetShown(not any)
        self.add:SetShown(not any)
    end

    for _, event in ipairs({ "BLACKLIST_CHANGED", "STATS_CHANGED", "SETTING_CHANGED" }) do V3.On(event, function() v.dirty = true end) end
    return v
end

Main.AddPage({ key = "stats", order = 80, name = "Statistics", icon = "nav-stats", shown = on, make = make })

V3.On("STATS_CHANGED", function() if Main.page == "stats" then Main:Later() end end)
