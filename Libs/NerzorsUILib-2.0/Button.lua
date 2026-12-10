-- NerzorsUILib-2.0 - buttons, links, marks, switch, check box, stars, tile
--
-- Everything that can be clicked has: tip (text), Usable(on).

local _, ns = ...
local Lib = ns.NerzorsUILib2
if not Lib then return end
local M = Lib.methods

-- over / Look / tooltip / click, shared by every button
local function base(ui, b, o)
    b.tip = o.tip
    b.usable = true
    b:SetMotionScriptsWhileDisabled(true)     -- a disabled one still explains itself
    b:SetScript("OnEnter", function(s)
        s.over = s.usable
        s:Look()
        if s.tip then ui:ShowTip(s, s.tip) end
    end)
    b:SetScript("OnLeave", function(s) s.over = false; s:Look(); ui:HideTip() end)
    b:SetScript("OnHide", function(s)
        s.over = false
        s:Look()
        if ui.tip and ui.tip.owner == s then ui:HideTip() end
    end)
    function b:Usable(on)
        on = on and true or false
        if on == self.usable then return end
        self.usable = on
        if on then self:Enable() else self.over = false; self:Disable() end
        self:SetAlpha(on and 1 or 0.45)
        self:Look()
    end
    return b
end

-- { text, onClick(self, mouseButton), style, height, minWidth, tip, small }
-- style: nil (framed), "pri" (filled), "danger", "chip"; small: smaller text and edge,
-- for a row of many
function M:Button(parent, o)
    local ui, style = self, o.style
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(o.height or (style == "chip" and 22 or 28))
    b.bg = ui:Fill(b, "BACKGROUND", "elev"); b.bg:SetAllPoints()
    b.border = ui:Border(b, "line")
    b.text = ui:Text(b, "", o.small and 12 or 13, "text", "CENTER")
    b.text:SetPoint("CENTER")
    function b:Look()
        if style == "pri" then
            ui:Paint(self.bg, "fill", "accent"); ui:Paint(self.text, "text", "onAccent")
            self.border(self.over and "text" or "accent")
        elseif style == "chip" then
            ui:Paint(self.bg, "fill", self.over and "hover" or "base")
            ui:Paint(self.text, "text", self.selected and "text" or "muted")
            self.border(self.selected and "accent" or "line")
        else
            ui:Paint(self.bg, "fill", self.over and "hover" or "elev")
            ui:Paint(self.text, "text", style == "danger" and "danger" or "text")
            self.border(style == "danger" and "danger" or self.over and "accent" or "line")
        end
    end
    function b:Measure()
        self:SetWidth(math.max(self.minWidth or 0, math.ceil(ui:TextWidth(self.text)) + ((style == "chip" or o.small) and 18 or 26)))
    end
    function b:Label(text, minWidth)
        self.text:SetText(text or "")
        self.minWidth = minWidth or o.minWidth
        self:Measure()
        return self
    end
    function b:Select(on) self.selected = on and true or false; self:Look() end
    base(ui, b, o)
    b:SetScript("OnClick", function(s, mouse) ui:CloseMenu(); if o.onClick then o.onClick(s, mouse) end end)
    b:Label(o.text)
    b:Look()
    ui.measured[#ui.measured + 1] = b
    ui.buttons[b] = true
    if ui.decor then Lib.Call(ui.decor, b) end
    return b
end

-- Text that acts as a link: { text, onClick, size, key, tip }
-- l:Fit(width) at most that wide, in more lines if it must be; returns its height
function M:Link(parent, o)
    local ui = self
    local b = CreateFrame("Button", nil, parent)
    b.text = ui:Text(b, "", o.size or 12, o.key or "muted")
    b.text:SetPoint("TOPLEFT", 0, -2)
    b.text:SetWordWrap(false)
    function b:Look() ui:Paint(self.text, "text", self.over and "accent" or o.key or "muted") end
    function b:Measure()
        if self.fit then return self:Fit(self.fit) end
        self:SetSize(math.ceil(ui:TextWidth(self.text)) + 2, 18)
    end
    function b:Fit(width)
        self.fit = width
        self.text:SetWidth(0)
        local w = math.ceil(ui:TextWidth(self.text)) + 2
        local wrap = w > width
        self.text:SetWordWrap(wrap)
        self.text:SetWidth(wrap and width or 0)
        local h = wrap and math.ceil(ui:TextHeight(self.text)) + 4 or 18
        self:SetSize(math.min(w, width), h)
        return h
    end
    function b:Label(text) self.text:SetText(text or ""); self:Measure(); return self end
    base(ui, b, o)
    b:SetScript("OnClick", function(s) ui:CloseMenu(); if o.onClick then o.onClick(s) end end)
    ui.measured[#ui.measured + 1] = b
    return b:Label(o.text)
end

-- { image, size, tip, onClick }; b:Set(image), b:Select(on)
function M:Icon(parent, o)
    local ui = self
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(o.size, o.size)
    b.bg = ui:Fill(b, "BACKGROUND", "hover", 0); b.bg:SetAllPoints()
    b.image = ui:Image(b, o.image, o.size - 8, "muted")
    b.image:SetPoint("CENTER")
    b.keys = { over = "hover", image = "muted" }
    function b:Look()
        local k = self.keys
        if k.bg then ui:Paint(self.bg, "fill", self.over and k.over or k.bg)
        else ui:Paint(self.bg, "fill", k.over, self.over and 1 or 0) end
        ui:Paint(self.image, "tint", self.over and "text" or self.selected and "accent" or k.image)
    end
    function b:Set(image) self.image:SetTexture(ui:File(image)) end
    function b:Select(on) self.selected = on and true or false; self:Look() end
    base(ui, b, o)
    b:SetScript("OnClick", function(s, mouse) ui:CloseMenu(); if o.onClick then o.onClick(s, mouse) end end)
    b:Look()
    return b
end

-- Outlined mark; text and outline share a colour. b:Set(text, key)
function M:Badge(parent)
    local ui = self
    local b = CreateFrame("Frame", nil, parent)
    b:SetHeight(19)
    b.border = ui:Border(b, "muted")
    b.text = ui:Text(b, "", 12, "muted", "CENTER")
    b.text:SetPoint("CENTER")
    function b:Measure() self:SetWidth(math.ceil(ui:TextWidth(self.text)) + 14) end
    function b:Set(text, key)
        self.text:SetText(text)
        ui:Paint(self.text, "text", key)
        self.border(key)
        self:Measure()
        self:Show()
    end
    b:Hide()
    ui.measured[#ui.measured + 1] = b
    return b
end

-- { onToggle(on), tip }; b:Set(on) does not call back
function M:Switch(parent, o)
    local ui = self
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(40, 20)
    ui:Fill(b, "BACKGROUND", "base"):SetAllPoints()
    b.border = ui:Border(b, "line")
    b.knob = ui:Fill(b, "ARTWORK", "muted")
    b.knob:SetSize(14, 14)
    function b:Look()
        ui:Paint(self.knob, "fill", self.on and "accent" or "muted")
        self.border((self.on or self.over) and "accent" or "line")
    end
    function b:Set(on)
        self.on = on and true or false
        self.knob:ClearAllPoints()
        self.knob:SetPoint(self.on and "RIGHT" or "LEFT", self.on and -3 or 3, 0)
        self:Look()
    end
    base(ui, b, o)
    b:SetScript("OnClick", function(s) ui:CloseMenu(); s:Set(not s.on); if o.onToggle then o.onToggle(s.on) end end)
    b:Set(o.on)
    return b
end

-- { text, onToggle(on), on, tip }; without a text just the box
function M:Check(parent, o)
    local ui = self
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(18, 18)
    b.box = CreateFrame("Frame", nil, b)
    b.box:SetSize(16, 16)
    b.box:SetPoint("LEFT")
    b.box.bg = ui:Fill(b.box, "BACKGROUND", "base"); b.box.bg:SetAllPoints()
    b.border = ui:Border(b.box, "line")
    b.mark = ui:Image(b.box, "check", 12, "accent"); b.mark:SetPoint("CENTER")
    b.text = ui:Text(b, "", 13, "text")
    b.text:SetPoint("LEFT", 24, 0)
    function b:Look() self.border((self.on or self.over) and "accent" or "line"); self.mark:SetShown(self.on) end
    function b:Set(on) self.on = on and true or false; self:Look() end
    function b:Measure()
        local w = ui:TextWidth(self.text)
        self:SetWidth(w > 0 and math.ceil(w) + 26 or 18)
    end
    function b:Label(text) self.text:SetText(text or ""); self:Measure(); return self end
    b.on = o.on and true or false
    base(ui, b, o)
    b:SetScript("OnClick", function(s, mouse) ui:CloseMenu(); s:Set(not s.on); if o.onToggle then o.onToggle(s.on, mouse) end end)
    b:Label(o.text)
    b:Look()
    ui.measured[#ui.measured + 1] = b
    return b
end

-- Five stars: { size, onRate(n) }; s:Set(n). Without onRate only to look at.
function M:Stars(parent, o)
    local ui, size = self, o.size or 14
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(5 * (size + 1), size)
    s.stars = {}
    local function show(n)
        for i = 1, 5 do s.stars[i].image:SetTexture(ui:File(i <= n and "star" or "star-empty")) end
    end
    for i = 1, 5 do
        local b = CreateFrame(o.onRate and "Button" or "Frame", nil, s)
        b:SetSize(size + 1, size)
        b:SetPoint("LEFT", (i - 1) * (size + 1), 0)
        b.image = ui:Image(b, "star", size, "star"); b.image:SetPoint("LEFT")
        if o.onRate then
            b:SetScript("OnEnter", function() show(i) end)
            b:SetScript("OnLeave", function() show(s.value) end)
            b:SetScript("OnClick", function() ui:CloseMenu(); s:Set(i); o.onRate(i) end)
        end
        s.stars[i] = b
    end
    function s:Set(n)
        self.value = math.max(0, math.min(5, n or 0))
        show(self.value)
    end
    s:Set(o.value)
    return s
end

-- Picture, title, text, optional switch and link: { onToggle(on), onLink(), onClick() }
-- t:Set({ image, title, text, key, on, link, selected }); t:Fit(width, minHeight)
-- returns the height it needs, so a row of tiles can share the tallest one.
function M:Tile(parent, o)
    local ui = self
    local t = CreateFrame(o.onClick and "Button" or "Frame", nil, parent)
    t.bg = ui:Fill(t, "BACKGROUND", "panel"); t.bg:SetAllPoints()
    t.border = ui:Border(t, "line")
    t.image = ui:Image(t, "diamond", 26, "accent"); t.image:SetPoint("TOPLEFT", 12, -12)
    t.title = ui:Text(t, "", 14, "text"); t.title:SetPoint("TOPLEFT", 48, -10)
    t.title:SetWordWrap(false)
    t.text = ui:Text(t, "", 12, "muted"); t.text:SetPoint("TOPLEFT", 48, -30)
    t.text:SetWordWrap(true)
    if o.onToggle then
        t.switch = ui:Switch(t, { onToggle = o.onToggle })
        t.switch:SetPoint("TOPRIGHT", -12, -12)
    end
    if o.onLink then
        t.link = ui:Link(t, { onClick = o.onLink, text = "" })
        t.link:SetPoint("BOTTOMLEFT", 48, 6)
        t.link:Hide()
    end
    function t:Look()
        ui:Paint(self.bg, "fill", (self.over or self.selected) and "hover" or "panel")
        self.border(self.on and "accent" or "line")
    end
    function t:Set(v)
        self.image:SetTexture(ui:File(v.image))
        self.title:SetText(v.title)
        self.text:SetText(v.text or "")
        ui:Paint(self.text, "text", v.key or "muted")
        self.on, self.selected = v.on and true or false, v.selected and true or false
        if self.switch then self.switch:Set(self.on) end
        if self.link then
            self.link:Label(v.link or "")
            self.link:SetShown(v.link ~= nil)
        end
        self:Look()
    end
    function t:Fit(width, minHeight)
        local side = self.switch and 64 or 12
        self.title:SetWidth(width - 48 - side)
        -- Below the switch the text may use the whole width
        self.text:SetWidth(width - 48 - 12)
        self.text:ClearAllPoints()
        self.text:SetPoint("TOPLEFT", 48, self.switch and -36 or -30)
        local h = (self.switch and 36 or 30) + math.ceil(ui:TextHeight(self.text)) + (self.link and self.link:IsShown() and 30 or 12)
        h = math.max(h, minHeight or 0, 50)
        self:SetSize(width, h)
        return h
    end
    if o.onClick then
        base(ui, t, o)
        t:SetScript("OnClick", function(s) ui:CloseMenu(); o.onClick(s) end)
    end
    return t
end
