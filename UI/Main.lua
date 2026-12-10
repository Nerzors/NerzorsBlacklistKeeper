local _, V3 = ...
local ui = V3.UI

local Main = { page = nil, query = "" }
V3.Main = Main

local WIDTH, HEIGHT = 1020, 580
local MIN_W, MIN_H, MAX_W, MAX_H = 940, 520, 1500, 1000
local NAV_W, NAV_SMALL, CARD_W = 204, 58, 272
local HEAD, TOP_NAV, FOOT = 91, 37, 37
local HOME, SEARCH = "home", "search"
Main.CARD_W = CARD_W

local function setting(id) return V3.Settings.Get("look." .. id) end
local function saved() return V3.db and V3.db.state or {} end

local pages, byKey = {}, {}
function Main.AddPage(p)
    pages[#pages + 1], byKey[p.key] = p, p
    table.sort(pages, function(a, b) return a.order < b.order end)
end
local function available(p) return p and (not p.shown or p.shown() ~= false) end

function Main.Pages()
    local t = {}
    for _, p in ipairs(pages) do
        if p.nav ~= false and available(p) then t[#t + 1] = { key = p.key, name = V3.L[p.name] } end
    end
    return t
end

local function start()
    local key = setting("startPage")
    if key == "last" then key = saved().page end
    local p = byKey[key]
    return p and p.nav ~= false and available(p) and key or HOME
end

local function navButton(parent, image, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(32)
    b.bg = ui:Fill(b, "BACKGROUND", "hover", 0); b.bg:SetAllPoints()
    local _, edges = ui:Border(b, "accent")
    b.image = ui:Image(b, image, 20, "accent")
    b.text = ui:Text(b, "", 13, "muted")
    b.text:SetWordWrap(false)
    b.count = ui:Text(b, "", 12, "muted", "RIGHT")
    b:SetScript("OnEnter", function(s) s.over = true; s:Look(); if s.tip then ui:ShowTip(s, s.tip) end end)
    b:SetScript("OnLeave", function(s) s.over = false; s:Look(); ui:HideTip() end)
    b:SetScript("OnHide", function(s) s.over = false; s:Look() end)
    b:SetScript("OnClick", function() ui:CloseMenu(); ui:HideTip(); onClick() end)
    function b:Look()
        local lit = self.on or self.over
        ui:Paint(self.bg, "fill", "hover", lit and 1 or 0)
        ui:Paint(self.text, "text", lit and "text" or "muted")
        for _, t in ipairs(edges) do t:SetShown(self.on and true or false) end
    end

    function b:Set(name, count, on, mode, counts)
        self.on = on
        self.text:SetText(name)
        self.count:SetText(count and tostring(count) or "")
        self.tip = mode == "small" and (count and ("%s (%d)"):format(name, count) or name) or nil
        self.image:ClearAllPoints(); self.text:ClearAllPoints(); self.count:ClearAllPoints()
        self.image:SetShown(mode ~= "top")
        self.text:SetShown(mode ~= "small")
        self.count:SetShown(mode ~= "small" and counts)
        if mode == "small" then
            self.image:SetPoint("CENTER")
        elseif mode == "top" then
            self.text:SetPoint("LEFT", 9, 0)
            self.count:SetPoint("LEFT", self.text, "RIGHT", 6, 0)
            self:SetWidth(self:Need(counts))
        else
            self.image:SetPoint("LEFT", 8, 0)
            self.count:SetPoint("RIGHT", -8, 0)
            self.text:SetPoint("LEFT", 36, 0); self.text:SetPoint("RIGHT", self.count, "LEFT", -6, 0)
        end
        self:Look()
    end

    function b:Need(counts)
        local w = ui:TextWidth(self.text) + 18
        if counts and self.count:GetText() ~= "" then w = w + ui:TextWidth(self.count) + 6 end
        return math.ceil(w)
    end
    return b
end

local function drawNav(f, mode)
    local nav = f.nav
    nav:ClearAllPoints(); nav.side:SetShown(mode ~= "top"); nav.below:SetShown(mode == "top")
    if mode == "top" then
        nav:SetPoint("TOPLEFT", 2, -HEAD); nav:SetPoint("TOPRIGHT", -2, -HEAD); nav:SetHeight(TOP_NAV - 1)
    else
        nav:SetPoint("TOPLEFT", 2, -HEAD); nav:SetPoint("BOTTOMLEFT", 2, FOOT); nav:SetWidth(mode == "small" and NAV_SMALL or NAV_W)
    end
    for _, p in ipairs(pages) do
        if p.nav ~= false and not p.button then
            p.button = navButton(nav, p.icon, function() Main:Open(p.key) end)
            nav.buttons[p.key] = p.button
        end
    end
    local shown, total = {}, 20
    for _, p in ipairs(pages) do
        if p.button then
            p.button:SetShown(available(p))
            if available(p) then
                shown[#shown + 1] = p
                p.button.count:SetText(tostring(p.count and p.count() or ""))
                p.button.text:SetText(V3.L[p.name])
                total = total + p.button:Need(true) + 4
            end
        end
    end

    local counts = mode ~= "top" or total <= f:GetWidth() - 24
    local x = 20
    for i, p in ipairs(shown) do
        local b = p.button
        b:Set(V3.L[p.name], p.count and p.count() or nil, Main.query == "" and Main.page == p.key, mode, counts)
        b:ClearAllPoints()
        if mode == "top" then
            b:SetPoint("LEFT", x, 0)
            x = x + b:GetWidth() + 4
        else
            b:SetPoint("TOPLEFT", 12, -10 - (i - 1) * 35); b:SetPoint("TOPRIGHT", -8, -10 - (i - 1) * 35)
        end
    end
    nav.fold:SetShown(mode ~= "top")
    nav.fold:Set(V3.L["Collapse"], nil, false, mode == "small" and "small" or "side", true)
    if mode == "small" then nav.fold.tip = V3.L["Expand"] end

    if mode == "small" then nav.fold.image:SetTexCoord(1, 0, 0, 1) else nav.fold.image:SetTexCoord(0, 1, 0, 1) end
end

local function build()
    local L = V3.L
    local f = ui:Window({ name = "Main", title = "Nerzors Blacklist Keeper", width = WIDTH, height = HEIGHT, crest = true, key = "main",
        resize = { MIN_W, MIN_H, MAX_W, MAX_H }, draw = function() Main:Draw() end,
        onDrop = function() Main.card:Moved() end, onHide = function() Main:Say(""); Main.card:Hidden() end })
    Main.frame = f
    f.grip:HookScript("OnMouseUp", function() saved().grownFrom = nil end)

    f.cog = ui:Icon(f.drag, { image = "cog", size = 28, tip = L["Settings"], onClick = function() V3.OpenSettings() end })
    f.cog:SetPoint("RIGHT", f.close, "LEFT", -2, 0)

    f.add = ui:Button(f, { text = "+ " .. L["Add player"], style = "pri", height = 30, onClick = function() V3.AddPlayer({}) end })
    f.add:SetPoint("TOPRIGHT", -24, -50)
    f.search = ui:Input(f, { hint = L["Search players, in all lists..."], height = 30,
        onText = function(text) Main.query = text:match("^%s*(.-)%s*$"); Main:Draw() end,
        onEnter = function()
            if Main.query ~= "" then byKey[SEARCH].view:Enter() end
        end,
        onEscape = function()
            if f.search:Get() == "" then return false end
            f.search:Set(""); Main.query = ""; Main:Draw()
            return true
        end })
    f.search:SetPoint("TOPLEFT", 26, -50); f.search:SetPoint("RIGHT", f.add, "LEFT", -10, 0)
    local line = ui:Line(f)
    line:SetPoint("TOPLEFT", 2, -HEAD + 1); line:SetPoint("TOPRIGHT", -2, -HEAD + 1)

    local nav = CreateFrame("Frame", nil, f)
    nav.buttons = {}
    nav.side = ui:Line(nav, nil, nil, 1, true)
    nav.side:SetPoint("TOPRIGHT"); nav.side:SetPoint("BOTTOMRIGHT")
    nav.below = ui:Line(nav)
    nav.below:SetPoint("BOTTOMLEFT"); nav.below:SetPoint("BOTTOMRIGHT")
    nav.fold = navButton(nav, "side-collapse", function() V3.Settings.Set("look.navSmall", not setting("navSmall")) end)
    nav.fold:SetPoint("BOTTOMLEFT", 12, 8); nav.fold:SetPoint("BOTTOMRIGHT", -8, 8)
    f.nav = nav

    f.body = CreateFrame("Frame", nil, f)
    f.dock = CreateFrame("Frame", nil, f)
    ui:Fill(f.dock, "BACKGROUND", "panel"):SetAllPoints()
    local edge = ui:Line(f.dock, nil, nil, 1, true)
    edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT")
    f.dock:SetWidth(CARD_W)

    local foot = ui:Line(f)
    foot:SetPoint("BOTTOMLEFT", 2, FOOT - 1); foot:SetPoint("BOTTOMRIGHT", -2, FOOT - 1)
    f.by = ui:Text(f, L["Created by Nerzors-Eredar (www.nerzors.de)"] .. "  " .. V3.version, 12, "muted", "RIGHT")
    f.by:SetPoint("BOTTOMRIGHT", -46, 13)
    f.status = ui:Text(f, "", 12, "muted")
    f.status:SetPoint("BOTTOMLEFT", 28, 13)
    f.status:SetWordWrap(false)
    f.undo = ui:Link(f, { text = L["Undo"], onClick = function()
        local fn = Main.undo
        Main:Say(L["Undone."])
        fn()
    end })
    f.undo:SetPoint("LEFT", f.status, "RIGHT", 10, 0)
    f.undo:Hide()
    Main:Bounds()
end

function Main:Bounds()
    local f, st = self.frame, saved()
    local dock = setting("card") == "dock"
    local screen = math.floor(UIParent:GetWidth() / ui.scale) - 20
    local min = math.min(dock and MIN_W + CARD_W + 10 or MIN_W, screen)
    local place = type(st.windows) == "table" and st.windows.main
    local w = type(place) == "table" and type(place.w) == "number" and place.w or f:GetWidth()
    f:SetBounds(min, MIN_H, math.max(min, MAX_W), MAX_H)
    f:Place("CENTER", dock and 0 or -155, 0)
    if dock and w < min then st.grownFrom = st.grownFrom or math.floor(w + 0.5) end
    if not dock and type(st.grownFrom) == "number" then
        f:SetWidth(math.max(min, math.min(MAX_W, st.grownFrom)))
        st.grownFrom = nil
        if place then f:SavePlace() end
    end
end

function Main:BodyWidth()
    local w = self.frame:GetWidth() - 4
    if setting("nav") ~= "top" then w = w - (setting("navSmall") and NAV_SMALL or NAV_W) end
    if self.frame.dock:IsShown() then w = w - CARD_W end
    return w
end

local function view(p)
    if not p.view then
        p.view = p.make(Main.frame.body)
        p.view:SetAllPoints(Main.frame.body)
    end
    return p.view
end

function Main:Draw()
    local f = self.frame
    if not f or not f:IsShown() then return end
    ui:HideTip()
    if not available(byKey[self.page]) then self.page = HOME end
    local current = self.query ~= "" and byKey[SEARCH] or byKey[self.page]

    f.add:Measure()

    local mode = setting("nav") == "top" and "top" or setting("navSmall") and "small" or "side"
    drawNav(f, mode)
    local top = mode == "top" and HEAD + TOP_NAV or HEAD
    local docked = self.card:IsOpen() and setting("card") == "dock"
    f.dock:SetShown(docked)
    f.dock:ClearAllPoints()
    f.dock:SetPoint("TOPRIGHT", -2, -top); f.dock:SetPoint("BOTTOMRIGHT", -2, FOOT)
    f.body:ClearAllPoints()
    if mode == "top" then f.body:SetPoint("TOPLEFT", 2, -top) else f.body:SetPoint("TOPLEFT", f.nav, "TOPRIGHT") end
    f.body:SetPoint("BOTTOMRIGHT", docked and -(CARD_W + 2) or -2, FOOT)

    for _, p in ipairs(pages) do
        if p.view and p ~= current then p.view:Hide() end
    end
    local ok, err = pcall(function()
        local v = view(current)
        v:Show()
        v:Draw(self:BodyWidth())
    end)
    if not ok then V3.Error(err) end
    self.reveal = nil
    self.card:Place()

    f.undo:Measure()
    f.status:SetWidth(0)
    f.status:SetWidth(math.min(ui:TextWidth(f.status) + 2, math.max(10, f:GetWidth() - ui:TextWidth(f.by) - f.undo:GetWidth() - 100)))
end
function Main:Refresh() self:Draw() end

function Main:Select(key, known) self.card:Open(key, known) end

local waiting = false
function Main:Later()
    if waiting or not self.frame or not self.frame:IsShown() then return end
    waiting = true
    C_Timer.After(0, function() waiting = false; Main:Draw() end)
end

function Main:Say(text, undo)
    self.undo = undo
    if not self.frame then return end
    self.frame.status:SetText(text or "")
    self.frame.undo:SetShown(undo ~= nil)
    self:Later()
end

function Main:Also(text)
    if not self.frame then return end
    local now = self.frame.status:GetText() or ""
    self.frame.status:SetText(now ~= "" and now .. " " .. text or text)
    self:Later()
end

local function go(key, o)
    Main.page = key
    saved().page = key
    local p = byKey[key]
    if o then view(p) end
    if p.view and p.view.Open then p.view:Open(o) end
end

function Main:Open(key, o)
    if not self.frame then build() end
    local p = byKey[key]
    if p and available(p) then
        self.query = ""
        self.frame.search:Set("")
        self:Say("")
        go(key, o)
    elseif not self.page then
        go(start())
    end
    if self.frame:IsShown() then self:Draw() else self.frame:Show() end

    if V3.News.Maybe then V3.News.Maybe() end
end
function Main:Toggle()
    if self.frame and self.frame:IsShown() then self.frame:Hide() else self:Open() end
end

for _, event in ipairs({ "BLACKLIST_CHANGED", "HISTORY_CHANGED", "IGNORE_CHANGED", "GROUP_CHANGED" }) do
    V3.On(event, function() Main:Later() end)
end
V3.On("SETTING_CHANGED", function(id)
    if id == "look.card" and Main.frame then Main:Bounds() end
    Main:Later()
end)
