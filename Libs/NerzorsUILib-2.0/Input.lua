-- NerzorsUILib-2.0 - text input, dropdown, slider

local _, ns = ...
local Lib = ns.NerzorsUILib2
if not Lib then return end
local M = Lib.methods

-- { hint, onText(text) while typing, onEnter(text), onEscape(), multi, max, height }
-- box:Set(text), box:Get(), box.edit. Several lines (multi) scroll.
function M:Input(parent, o)
    local ui, multi = self, o.multi
    local box = CreateFrame("Frame", nil, parent)
    box:SetHeight(o.height or (multi and 52 or 28))
    ui:Fill(box, "BACKGROUND", "base"):SetAllPoints()
    box.border = ui:Border(box, "line")

    local e
    if multi then
        local sf = CreateFrame("ScrollFrame", nil, box)
        sf:SetPoint("TOPLEFT", 8, -6); sf:SetPoint("BOTTOMRIGHT", -8, 6)
        e = CreateFrame("EditBox", nil, sf)
        e:SetSize(10, 10)
        sf:SetScrollChild(e)
        sf:SetScript("OnSizeChanged", function(_, w) e:SetWidth(w) end)
        -- The line with the cursor stays in view
        e:SetScript("OnCursorChanged", function(_, _, y, _, h)
            local top, seen, room = -y, sf:GetVerticalScroll() or 0, sf:GetHeight() or 0
            if top < seen then sf:SetVerticalScroll(math.max(0, top))
            elseif top + h > seen + room then sf:SetVerticalScroll(top + h - room) end
        end)
        sf:EnableMouse(true)
        sf:SetScript("OnMouseDown", function() e:SetFocus() end)
        sf:EnableMouseWheel(true)
        sf:SetScript("OnMouseWheel", function(_, delta)
            sf:SetVerticalScroll(math.max(0, math.min(sf:GetVerticalScrollRange() or 0, (sf:GetVerticalScroll() or 0) - delta * 40)))
        end)
        box.scroll = sf
    else
        e = CreateFrame("EditBox", nil, box)
        e:SetPoint("TOPLEFT", 8, 0); e:SetPoint("BOTTOMRIGHT", -8, 0)
    end
    e:SetAutoFocus(false)
    e:SetMultiLine(multi and true or false)
    e:SetFont(ui.font, 13, "")
    e:SetMaxLetters(o.max or (multi and 500 or 60))
    ui:Paint(e, "text", "text")

    box.hint = ui:Text(box, o.hint or "", 13, "muted")
    box.hint:SetPoint(multi and "TOPLEFT" or "LEFT", 8, multi and -7 or 0)
    box.hint:SetPoint("RIGHT", -8, 0)
    box.hint:SetWordWrap(false)
    local function hint() box.hint:SetShown((e:GetText() or "") == "" and not e:HasFocus()) end

    e:SetScript("OnTextChanged", function(s, user) hint(); if user and o.onText then o.onText(s:GetText()) end end)
    e:SetScript("OnEditFocusGained", function() ui:CloseMenu(); box.border("accent"); hint() end)
    e:SetScript("OnEditFocusLost", function() box.border("line"); hint() end)
    e:SetScript("OnEscapePressed", function(s) if not (o.onEscape and o.onEscape(s)) then s:ClearFocus() end end)
    if not multi then
        e:SetScript("OnEnterPressed", function(s) s:ClearFocus(); if o.onEnter then o.onEnter(s:GetText()) end end)
    end
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() e:SetFocus() end)
    box.edit = e

    function box:Set(text)
        text = text or ""
        if e:GetText() ~= text then e:SetText(text); e:SetCursorPosition(0) end
        hint()
    end
    function box:Get() return e:GetText() or "" end
    function box:Hint(text) self.hint:SetText(text or "") end
    return box
end

-- Tab goes through these inputs, Shift+Tab back; hidden ones are left out
function M:TabOrder(list)
    for i, box in ipairs(list) do
        box.edit:SetScript("OnTabPressed", function()
            local step = IsShiftKeyDown() and -1 or 1
            local k = i
            for _ = 1, #list do
                k = (k - 1 + step) % #list + 1
                if list[k]:IsVisible() then list[k].edit:SetFocus(); return end
            end
        end)
    end
end

-- { options = list of { key, label, font } (font: only for this label) or a function, onSelect(key), width, tip }
-- b:Set(key) does not call back
function M:Dropdown(parent, o)
    local ui = self
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(o.width or 180, 28)
    b.bg = ui:Fill(b, "BACKGROUND", "base"); b.bg:SetAllPoints()
    b.border = ui:Border(b, "line")
    b.text = ui:Text(b, "", 13, "text")
    b.text:SetPoint("LEFT", 8, 0); b.text:SetPoint("RIGHT", -26, 0)
    b.text:SetWordWrap(false)
    b.arrow = ui:Image(b, "down", 12, "muted"); b.arrow:SetPoint("RIGHT", -8, 0)
    b.tip, b.usable = o.tip, true

    local function list() return type(o.options) == "function" and o.options() or o.options end
    function b:Look() self.border(self.over and "accent" or "line") end
    function b:Set(key)
        self.key = key
        local label, font = "", nil
        for _, x in ipairs(list()) do if x[1] == key then label, font = x[2], x[3] end end
        ui:TextFont(self.text, font)
        self.text:SetText(label)
    end
    function b:Usable(on)
        on = on and true or false
        if on == self.usable then return end
        self.usable = on
        if on then self:Enable() else self.over = false; self:Disable() end
        self:SetAlpha(on and 1 or 0.45)
        self:Look()
    end
    b:SetMotionScriptsWhileDisabled(true)
    b:SetScript("OnEnter", function(s) s.over = s.usable; s:Look(); if s.tip then ui:ShowTip(s, s.tip) end end)
    b:SetScript("OnLeave", function(s) s.over = false; s:Look(); ui:HideTip() end)
    b:SetScript("OnClick", function(s)
        local items = {}
        for i, x in ipairs(list()) do
            items[i] = { text = x[2], font = x[3], checked = x[1] == s.key, onClick = function()
                s:Set(x[1])
                if o.onSelect then o.onSelect(x[1]) end
            end }
        end
        ui:HideTip()
        ui:Menu(s, items)
    end)
    b:Set(o.key)
    return b
end

-- { min, max, step, format(v) -> text, onChange(v) on every step, onDone(v) when
-- the mouse lets go and the value is a new one, width }. s:Set(v) does not call back
function M:Slider(parent, o)
    local ui = self
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(o.width or 140, 18)
    s:SetMinMaxValues(o.min, o.max)
    s:SetValueStep(o.step)
    s:SetObeyStepOnDrag(true)
    local track = ui:Line(s, "BACKGROUND", "line", 4)
    track:SetPoint("LEFT"); track:SetPoint("RIGHT")
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(12, 18)
    ui:Paint(thumb, "fill", "accent")
    s:SetThumbTexture(thumb)
    s.text = ui:Text(s, "", 13, "text")
    s.text:SetPoint("LEFT", s, "RIGHT", 10, 0)

    -- Steps from the minimum; not every client snaps while dragging
    local function snap(v)
        v = o.min + math.floor((v - o.min) / o.step + 0.5) * o.step
        v = math.max(o.min, math.min(o.max, v))
        return math.floor(v * 1000 + 0.5) / 1000
    end
    local function show(v) s.text:SetText(o.format and o.format(v) or tostring(v)) end
    local quiet = false
    s:SetScript("OnValueChanged", function(_, v)
        v = snap(v)
        if v == s.value then return end
        s.value = v
        show(v)
        if not quiet and o.onChange then o.onChange(v) end
    end)
    s:SetScript("OnMouseUp", function()
        if s.value ~= s.settled then
            s.settled = s.value
            if o.onDone then o.onDone(s.value) end
        end
    end)
    function s:Set(v)
        v = snap(v)
        quiet = true
        self:SetValue(v)
        quiet = false
        self.value, self.settled = v, v
        show(v)
    end
    s:Set(o.value or o.min)
    return s
end
