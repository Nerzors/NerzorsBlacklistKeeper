-- NerzorsUILib-2.0 - charts: columns (one per period), ranked bars, a number with its label
--
--   ui:Chart(parent, { kind = "columns" | "bars", onClick(item), tip(item) -> text })
--     chart:Set(items, width) lays it out, returns the height it takes.
--     items { { label, value, color } }: color a theme key or "rrggbb", "accent" if none.
--     With onClick every column or bar can be clicked; tip(item) when pointed at.
--   ui:Figure(parent, { onClick })   figure:Set(value, label); the caller sizes it

local _, ns = ...
local Lib = ns.NerzorsUILib2
if not Lib then return end
local M = Lib.methods

local COLUMNS_H, BAR_AREA, BELOW = 130, 104, 22
local ROW, BAR_H = 24, 10

-- A theme colour is repainted with the theme; one of its own is not
local function color(ui, t, c)
    if type(c) == "string" and c:match("^%x%x%x%x%x%x$") then
        ui.painted[t] = nil
        local rgb = Lib.Hex("#" .. c)
        t:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
    else
        ui:Paint(t, "fill", c or "accent")
    end
end

local function largest(items)
    local max = 0
    for _, item in ipairs(items) do max = math.max(max, item.value or 0) end
    return max > 0 and max or 1
end

-- Something to point at and click: a column or a bar
local function part(ui, chart, o)
    local b = CreateFrame(o.onClick and "Button" or "Frame", nil, chart)
    b.bg = ui:Fill(b, "BACKGROUND", "hover", 0); b.bg:SetAllPoints()
    b.fill = Lib.NoSnap(b:CreateTexture(nil, "ARTWORK"))
    b:EnableMouse(true)
    b:SetScript("OnEnter", function(s)
        if o.onClick then ui:Paint(s.bg, "fill", "hover", 1) end
        if o.tip and s.item then ui:ShowTip(s, o.tip(s.item)) end
    end)
    b:SetScript("OnLeave", function(s) ui:Paint(s.bg, "fill", "hover", 0); ui:HideTip() end)
    b:SetScript("OnHide", function(s)
        ui:Paint(s.bg, "fill", "hover", 0)
        if ui.tip and ui.tip.owner == s then ui:HideTip() end
    end)
    if o.onClick then b:SetScript("OnClick", function(s) ui:CloseMenu(); ui:HideTip(); o.onClick(s.item) end) end
    return b
end

local function column(ui, chart, o)
    local b = part(ui, chart, o)
    b.label = ui:Text(b, "", 11, "muted", "CENTER"); b.label:SetPoint("BOTTOM", 0, 5); b.label:SetWordWrap(false)
    b.value = ui:Text(b, "", 12, "text", "CENTER"); b.value:SetPoint("BOTTOM", b.fill, "TOP", 0, 3); b.value:SetWordWrap(false)
    b.fill:SetPoint("BOTTOM", 0, BELOW)
    return b
end

local function bar(ui, chart, o)
    local b = part(ui, chart, o)
    b:SetHeight(ROW)
    b.label = ui:Text(b, "", 13, "text"); b.label:SetPoint("LEFT", 6, 0); b.label:SetWordWrap(false)
    b.fill:SetHeight(BAR_H)
    b.value = ui:Text(b, "", 12, "muted"); b.value:SetPoint("LEFT", b.fill, "RIGHT", 6, 0); b.value:SetWordWrap(false)
    return b
end

function M:Chart(parent, o)
    local ui = self
    local chart = CreateFrame("Frame", nil, parent)
    chart.parts, chart.kind = {}, o.kind or "bars"
    local make = chart.kind == "columns" and column or bar

    function chart:Set(items, width)
        local max, n = largest(items), #items
        for i, item in ipairs(items) do
            local b = self.parts[i] or make(ui, self, o)
            self.parts[i], b.item = b, item
            b.value:SetText(tostring(item.value or 0))
            b.label:SetText(item.label or "")
            color(ui, b.fill, item.color)
            b:ClearAllPoints()
            if self.kind == "columns" then
                local step = width / math.max(1, n)
                b:SetPoint("TOPLEFT", math.floor((i - 1) * step), 0)
                b:SetSize(math.floor(step) - 2, COLUMNS_H)
                b.label:SetWidth(math.floor(step) - 2)
                b.fill:SetSize(math.max(4, math.min(36, math.floor(step) - 12)), math.max(1, (item.value or 0) / max * (BAR_AREA - 20)))
                ui:Paint(b.value, "text", (item.value or 0) > 0 and "text" or "muted")
            else
                -- The names get up to two fifths; the number needs room behind its bar
                local labelW = math.floor(math.min(180, width * 0.4))
                local room = math.max(20, width - labelW - 12 - 44)
                b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW); b:SetWidth(width)
                b.label:SetWidth(labelW - 8)
                b.fill:ClearAllPoints(); b.fill:SetPoint("LEFT", labelW + 6, 0)
                b.fill:SetWidth(math.max(2, (item.value or 0) / max * room))
            end
            b:Show()
        end
        for i = n + 1, #self.parts do self.parts[i]:Hide(); self.parts[i].item = nil end
        local h = self.kind == "columns" and COLUMNS_H or n * ROW
        self:SetSize(width, math.max(1, h))
        return h
    end
    return chart
end

function M:Figure(parent, o)
    local ui = self
    local f = CreateFrame(o and o.onClick and "Button" or "Frame", nil, parent)
    f:SetHeight(64)
    f.bg = ui:Fill(f, "BACKGROUND", "panel"); f.bg:SetAllPoints()
    f.border = ui:Border(f, "line")
    f.value = ui:Text(f, "", 22, "accent"); f.value:SetPoint("TOPLEFT", 14, -10); f.value:SetWordWrap(false)
    f.label = ui:Text(f, "", 12, "muted"); f.label:SetPoint("BOTTOMLEFT", 14, 10); f.label:SetWordWrap(false)
    function f:Look()
        ui:Paint(self.bg, "fill", self.over and "hover" or "panel")
        self.border(self.over and "accent" or "line")
    end
    function f:Set(value, label)
        self.value:SetText(tostring(value or 0))
        self.label:SetText(label or "")
    end
    -- The texts stay inside
    f:SetScript("OnSizeChanged", function(s, w)
        s.value:SetWidth(math.max(1, w - 28)); s.label:SetWidth(math.max(1, w - 28))
    end)
    if o and o.onClick then
        f:SetScript("OnEnter", function(s) s.over = true; s:Look() end)
        f:SetScript("OnLeave", function(s) s.over = false; s:Look() end)
        f:SetScript("OnHide", function(s) s.over = false; s:Look() end)
        f:SetScript("OnClick", function(s) ui:CloseMenu(); o.onClick(s) end)
    end
    f:Look()
    return f
end
