-- NerzorsUILib-2.0 - questions and the copy window

local _, ns = ...
local Lib = ns.NerzorsUILib2
if not Lib then return end
local M = Lib.methods

local WIDTH, PAD, TOP, SHIFT = 400, 26, 52, 24

-- ui:Confirm({
--     id       one window per id; asking again replaces the open question, which
--              then counts as No. Another id opens its own window beside it
--     font                 of the text, when it is not the usual one
--     title, text, yes, no,      yes = false: just the No button, to close it
--     onYes, onNo          No, Esc and the close button
--     extra, onExtra       third button, e.g. "Show entries"; no onNo
--     check, checked       check box; the answers get its state
--     checks = { { text, checked } }   several, one below the other: the answers get
--                          a table of their states as the second value
--     danger = true        Yes deletes something
--     enter = false | "no"  Enter does nothing, or is No; otherwise it is Yes
-- })
local function build(ui, id)
    local f = ui:Window({ name = "Confirm" .. tostring(id):gsub("[^%w_]", "_"), title = "", width = WIDTH, height = 160,
        strata = "FULLSCREEN_DIALOG", draw = function(w) w:Layout() end })
    f.text = ui:Text(f, "", 13, "text")
    f.text:SetPoint("TOPLEFT", PAD, -TOP)
    f.text:SetWordWrap(true)

    -- Answered once: a hide without an answer counts as No
    local function answer(kind)
        if f.answered then return end
        f.answered = true
        local o, on, states = f.o, f:Checked(), {}
        for i = 1, #(o.checks or {}) do states[i] = f.boxes[i].on or false end
        f:Hide()
        local fn = o[kind]
        if fn then fn(on, states) end
    end
    f.answer = answer
    f.yes = ui:Button(f, { text = "", style = "pri", onClick = function() answer("onYes") end })
    f.yesDanger = ui:Button(f, { text = "", style = "danger", onClick = function() answer("onYes") end })
    f.no = ui:Button(f, { text = "", onClick = function() answer("onNo") end })
    f.extra = ui:Button(f, { text = "", onClick = function() answer("onExtra") end })
    f.check = ui:Check(f, { text = "" })
    f.no:SetPoint("BOTTOMRIGHT", -PAD, 18)
    f.yes:SetPoint("RIGHT", f.no, "LEFT", -8, 0)
    f.yesDanger:SetPoint("RIGHT", f.no, "LEFT", -8, 0)
    f.extra:SetPoint("BOTTOMLEFT", PAD, 18)
    f.check:SetPoint("BOTTOMLEFT", PAD, 56)
    f.boxes = {}
    function f:Checked() return self.check:IsShown() and self.check.on or false end

    -- The check boxes shown, from the top
    function f:Shown()
        local t = {}
        if self.check:IsShown() then t[1] = self.check end
        for _, b in ipairs(self.boxes) do if b:IsShown() then t[#t + 1] = b end end
        return t
    end

    function f:Layout()
        local o = self.o
        if not o then return end
        local yes = o.danger and self.yesDanger or self.yes
        local buttons = yes:GetWidth() + 8 + self.no:GetWidth() + (self.extra:IsShown() and self.extra:GetWidth() + 16 or 0)
        local boxes, widest = self:Shown(), 0
        for _, b in ipairs(boxes) do widest = math.max(widest, b:GetWidth()) end
        local w = math.max(WIDTH, buttons + PAD * 2, widest + PAD * 2)
        self:SetWidth(math.ceil(w))
        self.text:SetWidth(math.ceil(w) - PAD * 2)
        for i, b in ipairs(boxes) do
            b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", PAD, 56 + (#boxes - i) * 28)
        end
        self:SetHeight(TOP + math.ceil(ui:TextHeight(self.text)) + 18 + #boxes * 28 + (#boxes > 0 and 2 or 0) + 28 + 18)
    end

    f:HookScript("OnHide", function() answer("onNo") end)

    -- Enter = Yes unless o.enter says otherwise, but never for something that
    -- deletes. Only taken when the
    -- window opens out of combat: then every other key is passed on to the
    -- game. In combat the game restricts that switch, so there the window
    -- takes no keys at all - Esc and the buttons work.
    f:SetScript("OnKeyDown", function(w, key)
        if key ~= "ENTER" or w.o.danger or w.o.enter == false then return end
        pcall(w.SetPropagateKeyboardInput, w, false)
        answer((w.o.enter == "no" or w.o.yes == false) and "onNo" or "onYes")
    end)
    f:HookScript("OnShow", function(w)
        local free = not InCombatLockdown() and pcall(w.SetPropagateKeyboardInput, w, true)
        pcall(w.EnableKeyboard, w, free and true or false)
    end)
    return f
end

function M:Confirm(o)
    self.confirms = self.confirms or {}
    local id = o.id or "default"
    local f = self.confirms[id]
    if not f then
        f = build(self, id)
        self.confirms[id] = f
    else
        f:Hide()       -- an open question counts as No
    end
    f.o, f.answered = o, false
    f:SetTitle(o.title or "")
    self:TextFont(f.text, o.font)
    f.text:SetText(o.text or "")
    local yes = o.yes or self.texts.yes or YES
    f.yes:Label(yes, 80); f.yesDanger:Label(yes, 80)
    f.yes:SetShown(not o.danger and o.yes ~= false); f.yesDanger:SetShown(o.danger and o.yes ~= false or false)
    f.no:Label(o.no or self.texts.no or NO, 80)
    local extra = o.extra ~= nil and o.onExtra ~= nil
    if extra then f.extra:Label(o.extra, 80) end
    f.extra:SetShown(extra)
    f.check:SetShown(o.check ~= nil)
    if o.check then f.check:Label(o.check) end
    f.check:Set(o.checked)
    local checks = o.checks or {}
    for i = 1, math.max(#checks, #f.boxes) do
        local c, b = checks[i], f.boxes[i]
        if c and not b then b = self:Check(f, { text = "" }); f.boxes[i] = b end
        if b then
            b:SetShown(c ~= nil)
            if c then b:Label(c[1]); b:Set(c[2]) end
        end
    end

    local others = 0
    for _, w in pairs(self.confirms) do if w ~= f and w:IsShown() then others = others + 1 end end
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", others * SHIFT, 80 - others * SHIFT)
    f:Show()
    return f
end

-- One line, selected, for Ctrl+C: { title, text, hint }. Esc and Enter close it;
-- the text stays as it is even if a key slips in.
function M:CopyBox(o)
    local f = self.copyBox
    if not f then
        f = self:Window({ name = "Copy", title = "", width = WIDTH, height = 132, strata = "FULLSCREEN_DIALOG" })
        f:SetPoint("CENTER", 0, 80)
        f.input = self:Input(f, { max = 1000, onEscape = function() f:Hide(); return true end, onEnter = function() f:Hide() end,
            onText = function()
                f.input:Set(f.copy)
                f.input.edit:HighlightText()
            end })
        f.input:SetPoint("TOPLEFT", PAD, -TOP); f.input:SetPoint("TOPRIGHT", -PAD, -TOP)
        f.hint = self:Text(f, "", 12, "muted")
        f.hint:SetPoint("TOPLEFT", f.input, "BOTTOMLEFT", 0, -10)
        self.copyBox = f
    end
    f.copy = o.text or ""
    f:SetTitle(o.title or "")
    f.hint:SetText(o.hint or self.texts.copy or "")
    f.input:Set(f.copy)
    f:Show()
    f.input.edit:SetFocus()
    f.input.edit:HighlightText()
    return f
end

-- A long text, selected, for Ctrl+C: { title, text, hint }. It scrolls, and stays as
-- it is. Without "|": a text box takes that as a code of the game.
function M:CopyText(o)
    local f = self.copyText
    if not f then
        f = self:Window({ name = "CopyText", title = "", width = 660, height = 480, strata = "FULLSCREEN_DIALOG" })
        f:SetPoint("CENTER")
        f.hint = self:Text(f, "", 12, "muted")
        f.hint:SetPoint("BOTTOMLEFT", PAD, 18); f.hint:SetPoint("RIGHT", -PAD, 0)
        f.input = self:Input(f, { multi = true, max = 0, height = 360, onEscape = function() f:Hide(); return true end,
            onText = function()
                f.input:Set(f.copy)
                f.input.edit:HighlightText()
            end })
        f.input:SetPoint("TOPLEFT", PAD, -TOP); f.input:SetPoint("BOTTOMRIGHT", -PAD, 44)
        self.copyText = f
    end
    f.copy = o.text or ""
    f:SetTitle(o.title or "")
    f.hint:SetText(o.hint or self.texts.copy or "")
    f:Show()
    f.input:Set(f.copy)
    f.input.edit:SetFocus()
    f.input.edit:HighlightText()
    return f
end
