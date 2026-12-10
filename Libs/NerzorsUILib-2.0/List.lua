-- NerzorsUILib-2.0 - scroll area, list with recycled rows, column heads, selection

local _, ns = ...
local Lib = ns.NerzorsUILib2
if not Lib then return end
local M = Lib.methods

local function bar(ui, parent)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("VERTICAL")
    s:SetWidth(8)
    ui:Fill(s, "BACKGROUND", "base"):SetAllPoints()
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(8, 40)
    ui:Paint(thumb, "fill", "line")
    s:SetThumbTexture(thumb)
    s:SetMinMaxValues(0, 0)
    s:SetValue(0)
    return s
end

-- A frame whose .child grows; call :Fit(height) after laying it out
function M:Scroll(parent)
    local ui = self
    local sf = CreateFrame("ScrollFrame", nil, parent)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(10, 10)
    sf:SetScrollChild(child)
    sf.child, sf.range = child, 0
    local b = bar(ui, parent)
    b:SetPoint("TOPLEFT", sf, "TOPRIGHT", 4, 0); b:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 4, 0)
    b:SetScript("OnValueChanged", function(_, v) sf:SetVerticalScroll(math.floor(v + 0.5)) end)
    sf.bar = b
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(_, d) ui:CloseMenu(); b:SetValue((b:GetValue() or 0) - d * 40) end)
    sf:SetScript("OnSizeChanged", function(s, w) child:SetWidth(w); if s.height then s:Fit(s.height) end end)
    sf:SetScript("OnShow", function() b:SetShown(sf.range > 0) end)
    sf:SetScript("OnHide", function() b:Hide() end)
    function sf:Fit(h)
        self.height = h
        child:SetHeight(math.max(1, h))
        local range = math.max(0, h - (self:GetHeight() or 0))
        if range < 0.5 then range = 0 end      -- sizes in the game are never quite round
        self.range = range
        b:SetMinMaxValues(0, range)
        if (b:GetValue() or 0) > range then b:SetValue(range) end
        b:SetShown(range > 0 and self:IsShown())
    end
    function sf:Top() b:SetValue(0); self:SetVerticalScroll(0) end
    return sf
end

-- { rowHeight, make(list) -> row, fill(row, item) }: only as many rows as fit.
-- l:Set(items, keep): keep = stay at the same place; l:Draw(); l:ScrollTo(index)
function M:List(parent, o)
    local ui, rowHeight = self, o.rowHeight
    local l = CreateFrame("Frame", nil, parent)
    l.rows, l.items, l.offset = {}, {}, 0
    local b = bar(ui, l)
    b:SetPoint("TOPRIGHT"); b:SetPoint("BOTTOMRIGHT")
    b:SetValueStep(1)
    l.bar = b
    -- 224 comes back from the game as 223.9999: the last row still fits
    function l:Count() return math.max(1, math.floor((self:GetHeight() or 0) / rowHeight + 0.02)) end
    function l:Draw()
        local count = self:Count()
        local max = math.max(0, #self.items - count)
        if self.offset > max then self.offset = max end
        b:SetMinMaxValues(0, max)
        b:SetShown(max > 0)
        for i = 1, math.max(count, #self.rows) do
            local row = self.rows[i]
            local item = i <= count and self.items[i + self.offset] or nil
            if item and not row then
                row = o.make(self)
                row:SetHeight(rowHeight)
                self.rows[i] = row
            end
            if row and item then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight)
                row:SetPoint("TOPRIGHT", max > 0 and -14 or 0, -(i - 1) * rowHeight)
                row.item, row.index = item, i + self.offset
                row:Show()
                o.fill(row, item)
            elseif row then
                row.item = nil
                row:Hide()
            end
        end
    end
    function l:Set(items, keep)
        self.items = items
        if not keep then self.offset = 0 end
        self:Draw()
        b:SetValue(self.offset)
    end
    function l:ScrollTo(index)
        local count = self:Count()
        local v = self.offset
        if index <= v then v = index - 1 elseif index > v + count then v = index - count end
        b:SetValue(math.max(0, v))
    end
    b:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v + 0.5)
        if v ~= l.offset then l.offset = v; ui:HideTip(); l:Draw() end
    end)
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(_, d) ui:CloseMenu(); b:SetValue(l.offset - d * 2) end)
    l:SetScript("OnSizeChanged", function() l:Draw() end)
    return l
end

-- Column heads: { onSort(key, desc) }; h:Set(columns, key, desc)
-- columns: { key, text, x, justify?, sort = false?, desc = true? (first click) }
function M:Header(parent, o)
    local ui = self
    local h = CreateFrame("Frame", nil, parent)
    h:SetHeight(24)
    h.line = ui:Line(h)
    h.line:SetPoint("BOTTOMLEFT"); h.line:SetPoint("BOTTOMRIGHT")
    h.cols = {}
    local function make(i)
        local b = CreateFrame("Button", nil, h)
        b:SetHeight(22)
        b.text = ui:Text(b, "", 12, "muted"); b.text:SetPoint("LEFT")
        b.arrow = ui:Image(b, "up", 9, "accent"); b.arrow:SetPoint("LEFT", b.text, "RIGHT", 4, 0)
        b:SetScript("OnEnter", function(s) if s.col.sort ~= false then ui:Paint(s.text, "text", "text") end end)
        b:SetScript("OnLeave", function(s) ui:Paint(s.text, "text", "muted") end)
        b:SetScript("OnClick", function(s)
            local c = s.col
            if c.sort == false then return end
            ui:CloseMenu()
            local desc
            if h.key == c.key then desc = not h.desc else desc = c.desc and true or false end
            o.onSort(c.key, desc)
        end)
        function b:Measure() self:SetWidth(math.ceil(ui:TextWidth(self.text)) + 16) end
        ui.measured[#ui.measured + 1] = b
        h.cols[i] = b
        return b
    end
    function h:Set(columns, key, desc)
        self.key, self.desc = key, desc and true or false
        for i, c in ipairs(columns) do
            local b = self.cols[i] or make(i)
            b.col = c
            b.text:SetText(c.text)
            b.arrow:SetTexture(ui:File(self.desc and "down" or "up"))
            b.arrow:SetShown(c.key == key)
            b:ClearAllPoints()
            b:SetPoint(c.justify == "RIGHT" and "RIGHT" or "LEFT", c.x, 0)
            b:Measure()
            b:Show()
        end
        for i = #columns + 1, #self.cols do self.cols[i]:Hide() end
    end
    return h
end

-- Which keys are ticked: s:Toggle(key), s:Has, s:Set(key, on), s:Range(keys, key)
-- (Shift: everything since the last one), s:All(keys), s:Clear, s:Keep(keys)
-- (drops what is gone), s:Count, s:List(keys) in the order of keys
function Lib.Selection()
    local s = { on = {} }
    function s:Has(key) return self.on[key] == true end
    function s:Set(key, on) self.on[key] = on and true or nil; self.last = key end
    function s:Toggle(key) self:Set(key, not self.on[key]) end
    function s:Range(keys, key)
        local from, to
        for i, k in ipairs(keys) do
            if k == self.last then from = i end
            if k == key then to = i end
        end
        if not to then return end
        if not from then self:Set(key, true) return end
        for i = math.min(from, to), math.max(from, to) do self.on[keys[i]] = true end
        self.last = key
    end
    function s:All(keys) for _, k in ipairs(keys) do self.on[k] = true end end
    function s:Clear() self.on, self.last = {}, nil end
    function s:Keep(keys)
        local there, on = {}, {}
        for _, k in ipairs(keys) do there[k] = true end
        for k in pairs(self.on) do if there[k] then on[k] = true end end
        self.on = on
        if not there[self.last] then self.last = nil end
    end
    function s:Count() local n = 0; for _ in pairs(self.on) do n = n + 1 end; return n end
    function s:List(keys)
        local t = {}
        for _, k in ipairs(keys) do if self.on[k] then t[#t + 1] = k end end
        return t
    end
    return s
end
