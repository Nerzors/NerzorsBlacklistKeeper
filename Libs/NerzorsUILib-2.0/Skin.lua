-- NerzorsUILib-2.0 - the crest frame, and themes with a picture and frame of their own
--
-- theme.skin = {
--     path   = folder of the files,
--     bg     = file of the background picture,
--     corner = { TOPLEFT = file, … }, line = { TOP = file, BOTTOM, LEFT, RIGHT },   windows
--     small  = { TOPLEFT = file, … }, fill = colour, edge = colour,                 tooltip, menu
-- }

local _, ns = ...
local Lib = ns.NerzorsUILib2
if not Lib then return end
local M = Lib.methods

local C = 22         -- bevelled corner of the crest
Lib.BEVEL = C        -- for extras that lie on the straight part of an edge
local EDGE = 2       -- its outline
local CS = 16        -- corner textures of a skin

local CORNERS = {
    { "TOPLEFT",     0, 1, 0, 1 },
    { "TOPRIGHT",    1, 0, 0, 1 },
    { "BOTTOMLEFT",  0, 1, 1, 0 },
    { "BOTTOMRIGHT", 1, 0, 1, 0 },
}

local function layout(frame, s)
    if not s.on then return end
    local w, h = frame:GetWidth() or 0, frame:GetHeight() or 0
    if w <= 0 or h <= 0 then return end
    local cs = math.max(1, math.min(CS, math.floor(math.min(w, h) / 2)))
    -- The picture in three bands, so it never shows under the bevelled corners
    local b = s.bands
    for i = 1, 3 do b[i]:ClearAllPoints() end
    b[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", cs, 0); b[1]:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -cs, -cs)
    b[2]:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -cs); b[2]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, cs)
    b[3]:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", cs, cs); b[3]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -cs, 0)
    if s.window then
        local u, v = cs / w, cs / h
        b[1]:SetTexCoord(u, 1 - u, 0, v); b[2]:SetTexCoord(0, 1, v, 1 - v); b[3]:SetTexCoord(u, 1 - u, 1 - v, 1)
    end
    for point, t in pairs(s.corners) do t:ClearAllPoints(); t:SetPoint(point); t:SetSize(cs, cs) end
    local l, th = s.lines, s.window and CS or s.ui:Pixels(frame, 2)
    for _, t in pairs(l) do t:ClearAllPoints() end
    l.TOP:SetPoint("TOPLEFT", cs, 0); l.TOP:SetPoint("TOPRIGHT", -cs, 0); l.TOP:SetHeight(th)
    l.BOTTOM:SetPoint("BOTTOMLEFT", cs, 0); l.BOTTOM:SetPoint("BOTTOMRIGHT", -cs, 0); l.BOTTOM:SetHeight(th)
    l.LEFT:SetPoint("TOPLEFT", 0, -cs); l.LEFT:SetPoint("BOTTOMLEFT", 0, cs); l.LEFT:SetWidth(th)
    l.RIGHT:SetPoint("TOPRIGHT", 0, -cs); l.RIGHT:SetPoint("BOTTOMRIGHT", 0, cs); l.RIGHT:SetWidth(th)
end

local function build(frame, s, sk)
    s.all, s.bands, s.corners, s.lines = {}, {}, {}, {}
    local function keep(t) s.all[#s.all + 1] = t; return t end
    local function part(layer) return keep(Lib.NoSnap(frame:CreateTexture(nil, layer))) end
    for i = 1, 3 do s.bands[i] = part("BACKGROUND") end
    for point in pairs(s.window and sk.corner or sk.small) do s.corners[point] = part("BORDER") end
    for side in pairs(sk.line) do s.lines[side] = part("BORDER") end
    -- A child watches the size: scripts of the frame itself belong to its owner
    s.watch = CreateFrame("Frame", nil, frame)
    s.watch:SetAllPoints()
    s.watch:SetScript("OnSizeChanged", function() layout(frame, s) end)
end

-- Two themes may both have a skin, so the files are set every time
local function dress(s, sk)
    local function image(t, file) t:SetTexture(sk.path .. file) end
    local function plain(t, c) t:SetColorTexture(c[1], c[2], c[3], 1) end
    for i = 1, 3 do
        if s.window then image(s.bands[i], sk.bg) else plain(s.bands[i], sk.fill) end
    end
    for point, t in pairs(s.corners) do image(t, (s.window and sk.corner or sk.small)[point]) end
    for side, t in pairs(s.lines) do
        if s.window then image(t, sk.line[side]) else plain(t, sk.edge) end
    end
end

local function applySkin(ui, frame, s)
    local sk = ui:Theme().skin
    s.on = sk ~= nil
    for _, t in ipairs(s.flat) do t:SetShown(not s.on) end
    if sk then
        if not s.all then build(frame, s, sk) end
        dress(s, sk)
    end
    for _, t in ipairs(s.all or {}) do t:SetShown(s.on) end
    layout(frame, s)
end

-- flat: the regions the frame shows without a skin; window: picture and wide frame
function M:Skin(frame, flat, window)
    local s = { ui = self, flat = flat, window = window }
    self.skinned[frame] = s
    applySkin(self, frame, s)
end

function M:ApplySkins()
    for frame, s in pairs(self.skinned) do applySkin(self, frame, s) end
end

function M:LayoutSkins()
    for frame, s in pairs(self.skinned) do layout(frame, s) end
end

-- Small frame for tooltips and menus
function M:Panel(frame)
    local bg = self:Fill(frame, "BACKGROUND", "base"); bg:SetAllPoints()
    local _, e = self:Border(frame, "accent")
    self:Skin(frame, { bg, e[1], e[2], e[3], e[4] })
end

-- The frame with bevelled corners, filled and outlined
function M:Crest(frame)
    local flat = {}
    local function keep(t) flat[#flat + 1] = t; return t end
    local t = keep(self:Fill(frame, "BACKGROUND", "base"))
    t:SetPoint("TOPLEFT", C, 0); t:SetPoint("BOTTOMRIGHT", -C, 0)
    t = keep(self:Fill(frame, "BACKGROUND", "base"))
    t:SetPoint("TOPLEFT", 0, -C); t:SetPoint("BOTTOMLEFT", 0, C); t:SetWidth(C)
    t = keep(self:Fill(frame, "BACKGROUND", "base"))
    t:SetPoint("TOPRIGHT", 0, -C); t:SetPoint("BOTTOMRIGHT", 0, C); t:SetWidth(C)

    local glow = keep(Lib.NoSnap(self:Image(frame, "glow", nil, "elev", "BORDER")))
    glow:SetPoint("TOPLEFT", C, -EDGE); glow:SetPoint("TOPRIGHT", -C, -EDGE)
    glow:SetHeight(math.min(260, math.floor((frame:GetHeight() or 260) * 0.6)))

    local function edge(vertical) return keep(self:Line(frame, "OVERLAY", "accent", EDGE, vertical)) end
    t = edge(); t:SetPoint("TOPLEFT", C, 0); t:SetPoint("TOPRIGHT", -C, 0)
    t = edge(); t:SetPoint("BOTTOMLEFT", C, 0); t:SetPoint("BOTTOMRIGHT", -C, 0)
    t = edge(true); t:SetPoint("TOPLEFT", 0, -C); t:SetPoint("BOTTOMLEFT", 0, C)
    t = edge(true); t:SetPoint("TOPRIGHT", 0, -C); t:SetPoint("BOTTOMRIGHT", 0, C)

    for _, c in ipairs(CORNERS) do
        local fill = keep(Lib.NoSnap(self:Image(frame, "corner-fill", C, "base", "BACKGROUND")))
        fill:SetPoint(c[1]); fill:SetTexCoord(c[2], c[3], c[4], c[5])
        local line = keep(Lib.NoSnap(self:Image(frame, "corner-edge", C, "accent", "OVERLAY")))
        line:SetPoint(c[1]); line:SetTexCoord(c[2], c[3], c[4], c[5])
    end
    self:Skin(frame, flat, true)
end
