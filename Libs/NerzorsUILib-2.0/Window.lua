-- NerzorsUILib-2.0 - windows
--
-- ui:Window({
--     name    = "Main",          global name: prefix .. name (Esc closes it)
--     title, width, height,
--     crest   = true,            the logo on top
--     key     = "main",          keeps place (and size) under this key
--     resize  = { minW, minH, maxW, maxH },
--     draw    = function(f) end, lays the window out: on show, new size, new theme
--     onDrop  = function(f) end, moved by hand; returns true when it saved the place
--     onHide  = function(f) end,
--     strata  = "HIGH",
-- })
-- f:SetTitle, f:Place(point, x, y), f:SavePlace, f:ForgetPlace, f:SetBounds, f:Toggle;
-- f.drag (title bar), f.title, f.close, f.grip

local _, ns = ...
local Lib = ns.NerzorsUILib2
if not Lib then return end
local M = Lib.methods

local POINTS = {}
for p in ("TOPLEFT TOP TOPRIGHT LEFT CENTER RIGHT BOTTOMLEFT BOTTOM BOTTOMRIGHT"):gmatch("%S+") do POINTS[p] = true end

local function number(v) return type(v) == "number" and v == v end

-- The saved place, or nil when there is none that makes sense
local function saved(ui, key)
    local all = key and ui.places()
    local p = type(all) == "table" and all[key]
    if type(p) ~= "table" or not POINTS[p.point] or not POINTS[p.rel] or not number(p.x) or not number(p.y) then return nil end
    return p, all
end

function M:Window(o)
    local ui = self
    local f = CreateFrame("Frame", ui.name .. o.name, UIParent)
    f:SetSize(o.width, o.height)
    f:SetFrameStrata(o.strata or "HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetScale(ui.scale)
    f:Hide()
    ui:Crest(f)

    local drag = CreateFrame("Frame", nil, f)
    drag:SetPoint("TOPLEFT"); drag:SetPoint("TOPRIGHT"); drag:SetHeight(46)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() ui:CloseMenu(); f:StartMoving() end)
    drag:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        ui:Align(f)
        if not (o.onDrop and o.onDrop(f)) then f:SavePlace() end
    end)
    f.drag = drag

    if o.crest and ui.logo then
        local top = CreateFrame("Frame", nil, f)
        top:SetSize(74, 74)
        top:SetPoint("CENTER", f, "TOP", 0, -3)
        top:SetFrameLevel(f:GetFrameLevel() + 30)
        local t = top:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ui.logo)
        t:SetAllPoints()
        f.crest = top
    end

    f.title = ui:Text(drag, o.title, 17, "accent")
    f.title:SetPoint("LEFT", drag, "LEFT", 26, -4)
    function f:SetTitle(text) self.title:SetText(text or "") end

    f.close = ui:Icon(drag, { image = "close", size = 26, tip = ui.texts.close, onClick = function() f:Hide() end })
    f.close:SetPoint("RIGHT", drag, "RIGHT", -20, -4)
    f.close.keys = { bg = "closeBg", over = "closeHover", image = "closeIcon" }
    f.close:Look()
    ui:Border(f.close, "closeEdge")

    -- ─── Place ──────────────────────────────────────────────────────────

    function f:SavePlace()
        local all = o.key and ui.places()
        local point, _, rel, x, y = self:GetPoint(1)
        if type(all) ~= "table" or not point then return end
        all[o.key] = { point = point, rel = rel or point, x = x or 0, y = y or 0, scale = ui.scale }
        if o.resize then
            all[o.key].w, all[o.key].h = math.floor(self:GetWidth() + 0.5), math.floor(self:GetHeight() + 0.5)
        end
    end
    function f:ForgetPlace()
        local all = o.key and ui.places()
        if type(all) == "table" then all[o.key] = nil end
    end
    -- The saved place, else this one
    function f:Place(point, x, y)
        local p = saved(ui, o.key)
        self:ClearAllPoints()
        if not p then
            self:SetPoint(point or "CENTER", UIParent, point or "CENTER", x or 0, y or 0)
            return false
        end
        -- Offsets count in the window's own scale
        local k = number(p.scale) and p.scale > 0 and p.scale / ui.scale or 1
        self:SetPoint(p.point, UIParent, p.rel, p.x * k, p.y * k)
        if o.resize and number(p.w) and number(p.h) then
            local b = self.bounds
            self:SetSize(math.max(b[1], math.min(b[3], p.w)), math.max(b[2], math.min(b[4], p.h)))
        end
        return true
    end
    function f:ApplyScale()
        local old = self:GetScale()
        if old == ui.scale then return end
        local point, rel, relPoint, x, y = self:GetPoint(1)
        self:SetScale(ui.scale)
        if not point then return end
        local k = old / ui.scale
        self:ClearAllPoints()
        self:SetPoint(point, rel, relPoint, (x or 0) * k, (y or 0) * k)
        local p = saved(ui, o.key)
        if p then p.x, p.y, p.scale = (x or 0) * k, (y or 0) * k, ui.scale end
    end

    -- ─── Size ───────────────────────────────────────────────────────────

    local function draw() if o.draw and f:IsShown() then o.draw(f) end end

    function f:SetBounds(minW, minH, maxW, maxH)
        self.bounds = { minW, minH, maxW, maxH }
        if self.SetResizeBounds then self:SetResizeBounds(minW, minH, maxW, maxH) end
        local w, h = self:GetWidth(), self:GetHeight()
        local w2, h2 = math.max(minW, math.min(maxW, w)), math.max(minH, math.min(maxH, h))
        if w2 ~= w or h2 ~= h then self:SetSize(w2, h2) end
    end
    if o.resize then
        f:SetResizable(true)
        f:SetBounds(o.resize[1], o.resize[2], o.resize[3], o.resize[4])
        f.grip = ui:Icon(f, { image = "grip", size = 24 })
        f.grip:SetPoint("BOTTOMRIGHT", -14, 8)
        f.grip:SetScript("OnMouseDown", function() ui:CloseMenu(); f:StartSizing("BOTTOMRIGHT") end)
        f.grip:SetScript("OnMouseUp", function()
            f:StopMovingOrSizing()
            f:SetSize(math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5))
            ui:Align(f)
            f:SavePlace()
            draw()
        end)
        f:SetScript("OnSizeChanged", draw)
    end

    -- ─── Show ───────────────────────────────────────────────────────────

    -- In front, and everything measured again in the next frame: the game
    -- loads a font file late, the first text of a session has width 0.
    f:SetScript("OnShow", function()
        f:Raise()
        ui:Sharpen()
        ui:Align(f)
        ui:Remeasure()
        draw()
        C_Timer.After(0, function()
            if not f:IsShown() then return end
            ui:Remeasure()
            draw()
            ui:Align(f)     -- the first layout may have changed its size
        end)
    end)
    f:SetScript("OnHide", function()
        ui:CloseMenu()
        ui:HideTip()
        if o.onHide then o.onHide(f) end
    end)
    function f:Toggle() self:SetShown(not self:IsShown()) end

    tinsert(UISpecialFrames, ui.name .. o.name)
    ui.windows[#ui.windows + 1] = f
    ui:OnDraw(draw)
    return f
end
