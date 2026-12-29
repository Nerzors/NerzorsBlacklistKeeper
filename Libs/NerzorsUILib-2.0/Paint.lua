-- NerzorsUILib-2.0 - themes, colours, the plain parts, measuring text

local _, ns = ...
local Lib = ns.NerzorsUILib2
if not Lib then return end
local M = Lib.methods

-- ─── Contrast (WCAG 2.x) ────────────────────────────────────────────────

local function linear(v)
    if v <= 0.03928 then return v / 12.92 end
    return ((v + 0.055) / 1.055) ^ 2.4
end
local function luminance(c)
    return 0.2126 * linear(c[1]) + 0.7152 * linear(c[2]) + 0.0722 * linear(c[3])
end

-- 1 (none) .. 21 (black on white)
function Lib.Contrast(a, b)
    local x, y = luminance(a), luminance(b)
    if x < y then x, y = y, x end
    return (x + 0.05) / (y + 0.05)
end

-- `top` over `under`, covering it by `alpha`
function Lib.Blend(top, under, alpha)
    local c = {}
    for i = 1, 3 do c[i] = top[i] * alpha + under[i] * (1 - alpha) end
    return c
end

Lib.MIN_CONTRAST = 4.5

-- The first colour readable on `fill`, else the one that contrasts most
function Lib.Readable(fill, ...)
    local best, ratio = nil, 0
    for i = 1, select("#", ...) do
        local c = select(i, ...)
        local r = Lib.Contrast(c, fill)
        if r >= Lib.MIN_CONTRAST then return c end
        if r > ratio then best, ratio = c, r end
    end
    return best
end

-- ─── Themes ─────────────────────────────────────────────────────────────

local function hex(s)
    return { tonumber(s:sub(2, 3), 16) / 255, tonumber(s:sub(4, 5), 16) / 255, tonumber(s:sub(6, 7), 16) / 255 }
end
Lib.Hex = hex

-- Colours as "#rrggbb": base panel elev hover line text muted accent inv.
-- Optional: danger ok star, closeBg closeHover closeEdge closeIcon (the close
-- button is only framed where a theme says so), alpha = { key = 0..1 } (how
-- much of a colour covers what is behind it), label, skin (Skin.lua).
-- onAccent and onDanger follow: readable text on those fills.
function Lib.Theme(d)
    local t = { label = d.label, skin = d.skin, alpha = d.alpha or { closeBg = 0, closeEdge = 0 } }
    local function set(key, value) t[key] = hex(d[key] or value) end
    for _, key in ipairs({ "base", "panel", "elev", "hover", "line", "text", "muted", "accent", "inv" }) do set(key) end
    set("danger", "#e87772"); set("ok", "#6cc46c"); set("star", "#f0c04a"); set("white", "#ffffff")
    set("closeBg", d.panel); set("closeHover", d.hover); set("closeEdge", d.line); set("closeIcon", d.muted)
    t.onAccent = Lib.Readable(t.accent, t.inv, t.text, t.base)
    t.onDanger = Lib.Readable(t.danger, t.inv, t.text, t.base)
    return t
end

-- ─── Painting ───────────────────────────────────────────────────────────
--
-- Every coloured region is registered, so a new theme only repaints.

local function apply(ui, obj, p)
    local th = ui:Theme()
    local c = th[p.key] or th.text
    local a = p.alpha or 1
    if p.kind == "fill" then
        obj:SetColorTexture(c[1], c[2], c[3], a * (th.alpha[p.key] or 1))
    elseif p.kind == "tint" then
        obj:SetVertexColor(c[1], c[2], c[3], a)
    else
        obj:SetTextColor(c[1], c[2], c[3], a)
    end
end

-- kind: "fill" plain colour, "tint" white picture, "text" font string / edit box
function M:Paint(obj, kind, key, alpha)
    local p = self.painted[obj]
    if p and p.kind == kind and p.key == key and p.alpha == alpha then return end
    p = p or {}
    p.kind, p.key, p.alpha = kind, key, alpha
    self.painted[obj] = p
    apply(self, obj, p)
end

function M:Repaint()
    for obj, p in pairs(self.painted) do apply(self, obj, p) end
    self:ApplySkins()
end

-- ─── Parts ──────────────────────────────────────────────────────────────

-- The game snaps every texture to pixels, and not both edges the same way: of two
-- lines of one pixel, one was drawn with two and one not at all (measured in game
-- 2026-11-25, UI scale 0.64 at 1440p). Without it the graphics card decides, the
-- same for every edge.
function Lib.NoSnap(t)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end

function M:Fill(parent, layer, key, alpha)
    local t = Lib.NoSnap(parent:CreateTexture(nil, layer or "BACKGROUND"))
    self:Paint(t, "fill", key, alpha)
    return t
end

-- The pictures that come with the library; every other name is the addon's
local OWN = {}
for name in ("close check down up grip cog star star-empty diamond diamond-empty corner-fill corner-edge glow"):gmatch("%S+") do OWN[name] = true end

function M:File(name) return (OWN[name] and self.media or self.icons) .. name .. ".png" end

function M:Image(parent, name, size, key, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(self:File(name))
    if size then t:SetSize(size, size) end
    if key then self:Paint(t, "tint", key) end
    return t
end

-- ─── Lines ──────────────────────────────────────────────────────────────
--
-- A pixel is painted when its middle is inside. A line of 0.8 pixels (small
-- window) misses every middle here and there, one of 1.3 hits two on one side
-- (seen in game 2026-11-24). So lines are whole pixels thick, at least one, and a
-- hair more: rounding errors must not make one vanish.

local HAIR = 0.004

-- Pixels per unit of `frame`; nil while the game does not know
local function density(frame)
    local _, height = GetPhysicalScreenSize()
    local scale = frame:GetEffectiveScale()
    if not height or height <= 0 or not scale or scale <= 0 then return nil end
    return scale * height / 768
end

-- `units` as a whole number of pixels, in units of `frame`
function M:Pixels(frame, units)
    local k = density(frame)
    if not k then return units end
    return (math.max(1, math.floor(units * k + 0.5)) + HAIR) / k
end

-- Moves a window by less than a pixel, so its edges stay clear of the middle of a
-- pixel, where a rounding error decides. Not to whole pixels: something centred in
-- it would be at a half. OFFSET is no simple fraction, so steps of 1.2 or 1.25
-- pixels never end up there either.
local OFFSET = 0.133

function M:Align(frame)
    local k = density(frame)
    local left, top = frame:GetLeft(), frame:GetTop()
    local point, rel, relPoint, x, y = frame:GetPoint(1)
    if not k or not left or not top or not point or frame:GetNumPoints() ~= 1 then return end
    local function off(v) return (math.floor(v * k - OFFSET + 0.5) + OFFSET) / k - v end
    local dx, dy = off(left), off(top)
    if math.abs(dx) < 0.001 and math.abs(dy) < 0.001 then return end
    frame:ClearAllPoints()
    frame:SetPoint(point, rel, relPoint, (x or 0) + dx, (y or 0) + dy)
end

local function sharpen(ui, t, l)
    local v = ui:Pixels(l.frame, l.units)
    if l.vertical then t:SetWidth(v) else t:SetHeight(v) end
end

-- A filled line; the caller anchors its two ends
function M:Line(frame, layer, key, units, vertical)
    local t = self:Fill(frame, layer or "ARTWORK", key or "line")
    local l = { frame = frame, units = units or 1, vertical = vertical }
    self.lines[t] = l
    sharpen(self, t, l)
    return t
end

-- Again when a pixel is no longer what it was: window size, the game's UI scale,
-- resolution. Asked for often, does something only then.
function M:Sharpen()
    local _, height = GetPhysicalScreenSize()
    local now = ("%s %s %s"):format(tostring(height), tostring(UIParent:GetEffectiveScale()), tostring(self.scale))
    if now == self.sharp then return end
    self.sharp = now
    for t, l in pairs(self.lines) do sharpen(self, t, l) end
    self:LayoutSkins()
    for _, f in ipairs(self.windows) do if f:IsShown() then self:Align(f) end end
end

-- Thin outline; returns a function that recolours it, and its four lines
function M:Border(frame, key)
    local t = {}
    for i = 1, 4 do t[i] = self:Line(frame, "BORDER", key, 1, i > 2) end
    t[1]:SetPoint("TOPLEFT"); t[1]:SetPoint("TOPRIGHT")
    t[2]:SetPoint("BOTTOMLEFT"); t[2]:SetPoint("BOTTOMRIGHT")
    t[3]:SetPoint("TOPLEFT"); t[3]:SetPoint("BOTTOMLEFT")
    t[4]:SetPoint("TOPRIGHT"); t[4]:SetPoint("BOTTOMRIGHT")
    return function(k) for i = 1, 4 do self:Paint(t[i], "fill", k) end end, t
end

function M:Text(parent, text, size, key, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(self.font, size or 13, "")
    fs:SetJustifyH(justify or "LEFT")
    fs:SetSpacing(2)
    fs.fontSize, fs.fontFile = size or 13, self.font
    if self.anywhere and fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(true) end
    fs:SetText(text or "")
    self:Paint(fs, "text", key or "text")
    return fs
end

-- ─── Measuring ──────────────────────────────────────────────────────────
--
-- A text that was never on screen can have no size yet: WoW: Forever reports 0
-- for a while after the client's first start. Until then an estimate is used,
-- and everything visible is drawn again shortly after.

local function again(ui)
    if not ui.inTimer then ui.tries = 0 end
    if ui.waiting or ui.tries >= 20 then return end
    ui.waiting = true
    C_Timer.After(ui.tries == 0 and 0 or 0.15, function()
        ui.waiting, ui.inTimer, ui.tries = false, true, ui.tries + 1
        -- Lay the text out anew: it may have been broken into lines without a font
        for fs in pairs(ui.cold) do
            local text = fs:GetText()
            ui.cold[fs] = nil
            fs:SetText("")
            fs:SetText(text or "")
        end
        Lib.Call(ui.Redraw, ui)
        ui.inTimer = false
    end)
end

local function estimate(text, size)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local _, n = text:gsub("[^\128-\191]", "")
    local _, wide = text:gsub("[\227-\237][\128-\191][\128-\191]", "")     -- Korean, Chinese
    return (n + wide * 0.6) * size * 0.62
end

local function late(ui, fs)
    ui.cold[fs] = true
    if fs:IsVisible() then again(ui) end
end

function M:TextWidth(fs)
    local w, text = fs:GetStringWidth() or 0, fs:GetText() or ""
    if w > 0 or text == "" then return w end
    late(self, fs)
    return estimate(text, fs.fontSize or 13)
end

function M:TextHeight(fs)
    local h, text = fs:GetStringHeight() or 0, fs:GetText() or ""
    if h > 0 or text == "" then return h end
    late(self, fs)
    local size, width, lines = fs.fontSize or 13, fs:GetWidth() or 0, 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
        lines = lines + (width > 1 and math.max(1, math.ceil(estimate(line, size) / width)) or 1)
    end
    return lines * (size * 1.2 + 2)
end

-- Widgets in rows, wrapped at `width` and centred in their row; returns the
-- height they take
function M:Flow(list, width, x0, y0, gap)
    gap = gap or 6
    local row, x, y, tall = {}, 0, 0, 0
    local function place()
        for _, p in ipairs(row) do
            p[1]:ClearAllPoints()
            p[1]:SetPoint("TOPLEFT", (x0 or 0) + p[2], -(y0 or 0) - y - math.floor((tall - p[1]:GetHeight()) / 2))
        end
    end
    for _, w in ipairs(list) do
        local ww = w:GetWidth()
        if x > 0 and x + ww > width then
            place()
            row, x, y, tall = {}, 0, y + tall + gap, 0
        end
        row[#row + 1] = { w, x }
        x, tall = x + ww + gap, math.max(tall, w:GetHeight())
    end
    place()
    return y + tall
end
