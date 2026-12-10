local _, V3 = ...
local ui, News = V3.UI, V3.News

local WIDTH, HEIGHT, FOOT = 600, 620, 56
local PAD, GAP = 14, 10
local f, child
local folded = {}
local pending = false

local KINDS = {
    new = { "New", "ok" },
    fixed = { "Fixed", "accent" },
    changed = { "Changed", "star" },
    note = { "Note (news section)", "muted" },
}

local function piece(pool, make)
    pool.n = pool.n + 1
    local p = pool[pool.n]
    if not p then p = make(); pool[pool.n] = p end
    return p
end
local function rest(pool) for i = pool.n + 1, #pool do pool[i]:Hide() end end

local function arrow(t, open)
    if open then t:SetTexCoord(0, 1, 0, 1) else t:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1) end
end

local function hex(key)
    local c = ui:Theme()[key]
    return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255)
end

local function day(iso)
    local y, m, d = tostring(iso or ""):match("^(%d+)-(%d+)-(%d+)$")
    if not y then return "" end
    return (V3.L["%d.%m.%Y"]:gsub("%%d", d):gsub("%%m", m):gsub("%%Y", y))
end

local function makeCard()
    local c = CreateFrame("Frame", nil, child)
    ui:Fill(c, "BACKGROUND", "panel"):SetAllPoints()
    local h = CreateFrame("Button", nil, c)
    h:SetPoint("TOPLEFT"); h:SetPoint("TOPRIGHT"); h:SetHeight(38)
    h.arrow = ui:Image(h, "down", 12, "muted"); h.arrow:SetPoint("LEFT", PAD, 0)
    h.title = ui:Text(h, "", 15, "accent"); h.title:SetPoint("LEFT", PAD + 20, 0); h.title:SetWordWrap(false)
    h.date = ui:Text(h, "", 12, "muted"); h.date:SetWordWrap(false)
    h:SetScript("OnEnter", function() ui:Paint(h.arrow, "tint", "accent") end)
    h:SetScript("OnLeave", function() ui:Paint(h.arrow, "tint", "muted") end)
    h:SetScript("OnClick", function() folded[c.version] = c.open; News.Draw() end)
    c.head = h
    c.badge = ui:Badge(c); c.badge:SetPoint("TOPRIGHT", -PAD, -10)
    c.pills, c.rows = { n = 0 }, { n = 0 }
    return c
end

local function makePill(c) return function() return ui:Badge(c) end end

local function makeRow(c)
    return function()
        local r = CreateFrame("Button", nil, c)
        r.bg = ui:Fill(r, "BACKGROUND", "elev"); r.bg:SetAllPoints()
        r.border, r.edges = ui:Border(r, "accent")
        r.dot = ui:Text(r, "•", 13, "accent")
        r.text = ui:Text(r, "", 13, "text")
        r.show = ui:Text(r, "", 12, "accent", "RIGHT"); r.show:SetPoint("BOTTOMRIGHT", -8, 7); r.show:SetWordWrap(false)
        r:SetScript("OnEnter", function(s) if s.go then ui:Paint(s.bg, "fill", "hover") end end)
        r:SetScript("OnLeave", function(s) if s.go then ui:Paint(s.bg, "fill", "elev") end end)
        r:SetScript("OnClick", function(s)
            if not s.go then return end

            local go = s.go
            f:Hide()
            News.Go(go)
        end)
        return r
    end
end

local function drawRow(r, item, w, y)
    local L = V3.L
    local pad = item.go and 8 or 0
    r.go = item.go
    r:EnableMouse(item.go ~= nil)
    r.bg:SetShown(item.go ~= nil); ui:Paint(r.bg, "fill", "elev")
    for _, t in ipairs(r.edges) do t:SetShown(item.go ~= nil) end
    local text = item.text
    if item.module then
        local tag = L[item.module.name] .. (item.off and " · " .. L["Module off"] or "")
        text = hex(item.off and "muted" or "accent") .. tag .. "|r  " .. text
    end
    r.dot:ClearAllPoints(); r.dot:SetPoint("TOPLEFT", pad, -pad)
    r.text:ClearAllPoints(); r.text:SetPoint("TOPLEFT", pad + 14, -pad)
    r.text:SetWidth(w - 2 * pad - 14)
    r.text:SetText(text)
    local h = math.ceil(ui:TextHeight(r.text)) + 2 * pad
    r.show:SetShown(item.go ~= nil)
    if item.go then
        r.show:SetText(L["Show me"] .. " »")
        h = h + 18
    end
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", PAD, -y); r:SetSize(w, h)
    r:Show()
    return h
end

local function isOpen(e, i, anyUnread)
    if folded[e.version] ~= nil then return not folded[e.version] end
    if anyUnread then return e.unread end
    return i == 1
end

local function drawCard(c, e, i, anyUnread, w, y)
    local L = V3.L
    local open = isOpen(e, i, anyUnread)
    c.version, c.open = e.version, open
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", 0, -y); c:SetWidth(w)
    local h = c.head
    arrow(h.arrow, open)
    h.title:SetText(e.version)
    h.date:SetText(day(e.date))
    h.date:ClearAllPoints(); h.date:SetPoint("LEFT", h.title, "RIGHT", 10, -1)
    if e.unread then c.badge:Set(L["Unread"], "accent") else c.badge:Hide() end
    c.pills.n, c.rows.n = 0, 0
    local y2 = 38
    if open then
        y2 = y2 + 2
        for _, s in ipairs(e.sections) do
            local kind = KINDS[s.kind] or KINDS.note
            local p = piece(c.pills, makePill(c))
            p:Set(L[kind[1]], kind[2])
            p:ClearAllPoints(); p:SetPoint("TOPLEFT", PAD, -y2)
            y2 = y2 + 19 + 8
            for _, item in ipairs(s.items) do
                y2 = y2 + drawRow(piece(c.rows, makeRow(c)), item, w - 2 * PAD, y2) + 6
            end
            y2 = y2 + 6
        end
        y2 = y2 + 2
    end
    rest(c.pills); rest(c.rows)
    c:SetHeight(y2)
    c:Show()
    return y2
end

local function build()
    local L = V3.L
    f = ui:Window({ name = "News", title = L["What's new?"], width = WIDTH, height = HEIGHT, crest = true, key = "news",
        resize = { 480, 420, 900, 1000 }, draw = function() News.Draw() end, onHide = function() News.Seen() end })
    f:Place("CENTER", 0, 0)
    local top = ui:Line(f); top:SetPoint("TOPLEFT", 2, -50); top:SetPoint("TOPRIGHT", -2, -50)
    local foot = ui:Line(f); foot:SetPoint("BOTTOMLEFT", 2, FOOT); foot:SetPoint("BOTTOMRIGHT", -2, FOOT)
    f.scroll = ui:Scroll(f)
    f.scroll:SetPoint("TOPLEFT", 26, -64); f.scroll:SetPoint("BOTTOMRIGHT", -36, FOOT + 8)
    child = f.scroll.child
    f.empty = ui:Text(child, L["Nothing new here yet."], 13, "muted"); f.empty:SetPoint("TOPLEFT", 0, -4)
    f.ok = ui:Button(f, { text = L["Got it"], style = "pri", height = 30, minWidth = 140, onClick = function() f:Hide() end })
    f.ok:SetPoint("BOTTOM", 0, 13)
    f.cards = { n = 0 }
    News.frame = f
end

function News.Draw()
    if not f or not f:IsShown() then return end
    f:SetTitle(V3.L["What's new?"])
    local list = News.Visible()
    local w = math.floor(f:GetWidth() - 26 - 36)
    child:SetWidth(w)
    local anyUnread = false
    for _, e in ipairs(list) do if e.unread then anyUnread = true end end
    f.cards.n = 0
    local y = 0
    for i, e in ipairs(list) do
        y = y + drawCard(piece(f.cards, makeCard), e, i, anyUnread, w, y) + GAP
    end
    rest(f.cards)
    f.empty:SetShown(#list == 0)
    f.scroll:Fit(math.max(0, y - GAP))
end

function News.Open()
    if not f then build() end
    if f:IsShown() then News.Draw() else f.scroll:Top(); f:Show() end
end

function News.Maybe()
    if pending or (f and f:IsShown()) or V3.Intro.Due() then return end
    local latest = News.Latest()
    if not latest or not News.Unread(latest) then return end
    local any = false
    for _, e in ipairs(News.Visible()) do if e.unread then any = true end end
    if not any then News.Seen(); return end
    pending = true
    C_Timer.After(0.4, function()
        pending = false
        local Main, Intro = V3.Main, V3.Intro
        if not (Main.frame and Main.frame:IsShown()) or V3.Tour.Running() or Intro.frame and Intro.frame:IsShown() then return end
        News.Open()
    end)
end

V3.WhenOpen(function()
    V3.AddCommand("news", function(args)
        if args == "unread" then
            V3.db.state.news = nil
            V3.Print("news: all unread, open the main window")
            return
        end
        News.Open()
    end)
end)
