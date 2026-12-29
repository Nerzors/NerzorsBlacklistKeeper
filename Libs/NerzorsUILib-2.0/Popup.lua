-- NerzorsUILib-2.0 - tooltip and menu, one of each per addon

local _, ns = ...
local Lib = ns.NerzorsUILib2
if not Lib then return end
local M = Lib.methods

-- ─── Tooltip ────────────────────────────────────────────────────────────

local TIP_W = 280

-- Right of `anchor`; the game keeps it on the screen
function M:ShowTip(anchor, text)
    if not text then return end
    local tip = self.tip
    if not tip then
        tip = CreateFrame("Frame", nil, UIParent)
        tip:SetFrameStrata("TOOLTIP")
        tip:SetFrameLevel(200)
        tip:SetClampedToScreen(true)
        tip:SetScale(self.scale)
        self:Panel(tip)
        tip.text = self:Text(tip, "", 13, "text")
        tip.text:SetPoint("CENTER")
        self.tip = tip
        self.floating[#self.floating + 1] = tip
        self:OnDraw(function() if tip:IsShown() then tip:Fit() end end)
        function tip.Fit()
            tip.text:SetWidth(0)
            local w = self:TextWidth(tip.text)
            if w > TIP_W then w = TIP_W; tip.text:SetWidth(TIP_W) end
            tip:SetSize(math.ceil(w) + 20, math.ceil(self:TextHeight(tip.text)) + 12)
        end
    end
    self:Sharpen()
    tip.owner = anchor
    tip.text:SetText(text)
    tip:Show()
    tip:Fit()
    tip:ClearAllPoints()
    tip:SetPoint("LEFT", anchor, "RIGHT", 8, 0)
    self:Align(tip)
end

function M:HideTip()
    if self.tip then self.tip:Hide() end
end

-- ─── Menu ───────────────────────────────────────────────────────────────

local ROW, SEP, MAX = 26, 9, 16      -- MAX rows at once, more by mouse wheel

function M:CloseMenu()
    if self.menu then self.menu:Hide() end
end

local function build(ui)
    local blocker = CreateFrame("Button", nil, UIParent)
    blocker:SetFrameStrata("TOOLTIP")
    blocker:SetFrameLevel(50)
    blocker:SetAllPoints(UIParent)
    blocker:RegisterForClicks("LeftButtonDown", "RightButtonDown")
    blocker:SetScript("OnClick", function() ui:CloseMenu() end)
    blocker:Hide()

    local m = CreateFrame("Frame", ui.name .. "Menu", UIParent)
    m:SetFrameStrata("TOOLTIP")
    m:SetFrameLevel(60)
    m:SetClampedToScreen(true)
    m:EnableMouse(true)
    m:EnableMouseWheel(true)
    m:SetScale(ui.scale)
    m:Hide()
    ui:Panel(m)
    m.rows, m.items, m.offset, m.blocker = {}, {}, 0, blocker
    m.more = ui:Image(m, "down", 10, "muted")
    m.more:SetPoint("BOTTOM", 0, 2)
    m.less = ui:Image(m, "up", 10, "muted")
    m.less:SetPoint("TOP", 0, -2)
    m:SetScript("OnHide", function() blocker:Hide(); ui:HideTip(); m.owner = nil end)
    m:SetScript("OnMouseWheel", function(_, d)
        m.offset = math.max(0, math.min(#m.items - MAX, m.offset - d))
        if #m.items > MAX then m:Draw() end
    end)

    local function row(i)
        local r = m.rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, m)
        r.bg = ui:Fill(r, "BACKGROUND", "hover", 0); r.bg:SetAllPoints()
        r.line = ui:Line(r)
        r.line:SetPoint("LEFT", 8, 0); r.line:SetPoint("RIGHT", -8, 0)
        r.text = ui:Text(r, "", 13, "text")
        r.check = ui:Image(r, "check", 14, "accent"); r.check:SetPoint("LEFT", 7, 0)
        r:SetScript("OnEnter", function(s)
            if not s.item.disabled and not s.item.title and not s.item.separator then ui:Paint(s.bg, "fill", "hover", 1) end
            if s.item.tip then ui:ShowTip(s, s.item.tip) end
        end)
        r:SetScript("OnLeave", function(s) ui:Paint(s.bg, "fill", "hover", 0); ui:HideTip() end)
        r:SetScript("OnClick", function(s)
            local item = s.item
            if item.disabled or item.title or item.separator then return end
            ui:CloseMenu()
            if item.onClick then item.onClick() end
        end)
        m.rows[i] = r
        return r
    end

    function m:Draw()
        local pad = ui:Theme().skin and 5 or 2
        local count = math.min(MAX, #self.items)
        local w, y = self.minWidth, pad
        for i = 1, count do
            local r, item = row(i), self.items[i + self.offset]
            local h = item.separator and SEP or ROW
            r.item = item
            ui:TextFont(r.text, item.font)
            r.text:SetText(item.separator and "" or item.text)
            r.text:ClearAllPoints()
            r.text:SetPoint("LEFT", item.title and 10 or 26, 0)
            ui:Paint(r.text, "text", item.title and "accent" or item.disabled and "muted" or item.danger and "danger" or "text", item.disabled and 0.6 or nil)
            ui:Paint(r.bg, "fill", "hover", 0)
            r.line:SetShown(item.separator and true or false)
            r.check:SetShown(item.checked and true or false)
            r:SetHeight(h)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", pad, -y)
            r:SetPoint("TOPRIGHT", -pad, -y)
            r:Show()
            y = y + h
        end
        for i = count + 1, #self.rows do self.rows[i]:Hide() end
        -- The widest entry counts, shown or not, so scrolling keeps the width
        if not self.widest then
            self.widest = 0
            for i = 1, count do self.widest = math.max(self.widest, ui:TextWidth(self.rows[i].text) + 44 + pad * 2) end
        end
        w = math.max(w, self.widest)
        self.more:SetShown(self.offset + MAX < #self.items)
        self.less:SetShown(self.offset > 0)
        self:SetSize(math.ceil(w), y + pad)
    end
    ui:OnDraw(function() if m:IsShown() then m.widest = nil; m:Draw() end end)
    ui.menu = m
    ui.floating[#ui.floating + 1] = m
    tinsert(UISpecialFrames, ui.name .. "Menu")
    return m
end

-- items: { text, onClick, checked, disabled, danger, tip, font } | { text, title = true }
-- | { separator = true }. anchor: below it; nil: at the mouse. It closes with
-- its anchor, on a click elsewhere, with Esc.
function M:Menu(anchor, items, minWidth)
    local m = self.menu or build(self)
    self:Sharpen()
    m.items, m.offset, m.widest = items, 0, nil
    m.minWidth = minWidth or (anchor and anchor:GetWidth()) or 190
    m:ClearAllPoints()
    if anchor then
        m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
        if not anchor.menuHooked then
            anchor.menuHooked = true
            anchor:HookScript("OnHide", function() if m.owner == anchor then m:Hide() end end)
        end
    else
        local x, y = GetCursorPosition()
        local s = m:GetEffectiveScale()
        m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
    end
    m.owner = anchor
    m.blocker:Show()
    m:Show()
    m:Draw()
    -- No room below: above, instead of over what it belongs to
    if anchor then
        local k = anchor:GetEffectiveScale() / m:GetEffectiveScale()
        local below, h = (anchor:GetBottom() or 0) * k, m:GetHeight() + 2
        if below < h and (UIParent:GetHeight() * UIParent:GetEffectiveScale() / m:GetEffectiveScale()) - (anchor:GetTop() or 0) * k > h then
            m:ClearAllPoints()
            m:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 2)
        end
    end
    self:Align(m)
    return m
end
