-- NerzorsUILib-2.0 - windows and widgets with themes, for addons by Nerzors
--
-- Every addon gets an object of its own, so two addons never share a theme,
-- a scale or a menu:
--
--   local ui = LibStub("NerzorsUILib-2.0"):New({
--       name   = "MyAddon",             prefix of the global frame names
--       media  = "…\\NerzorsUILib-2.0\\Media\\",
--       icons  = "…\\Media\\Icons\\",   the addon's own white pictures
--       logo   = "…\\logo.png",         for windows with a crest
--       font   = "…\\Font.ttf",
--       themes = { key = Lib.Theme({ … }) }, order = { key, … }, theme = key,
--       places = function() return table end,   where windows keep their place
--       texts  = { close = "Close", yes = "Yes", no = "No", copy = "Press Ctrl+C" },
--   })
--
-- Files: Paint (colours, text, measuring), Skin, Window, Popup (tooltip, menu),
-- Button, Input, List, Dialog. Widgets take a table of options; the plain
-- parts (Fill, Line, Image, Text, Border) take arguments.
--
-- Nothing in here knows NBK. Texts come from the addon.

local _, ns = ...
local MAJOR, MINOR = "NerzorsUILib-2.0", 4
local Lib = LibStub:NewLibrary(MAJOR, MINOR)
-- nil when a newer copy is loaded: the other files of this one then do nothing
ns.NerzorsUILib2 = Lib
if not Lib then return end

Lib.MIN_SCALE, Lib.MAX_SCALE = 0.5, 2

Lib.methods = Lib.methods or {}
Lib.mt = Lib.mt or { __index = Lib.methods }
local M = Lib.methods

-- One bad listener must not stop the others
function Lib.Call(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then geterrorhandler()(err) end
end

function Lib:New(o)
    local ui = setmetatable({
        name = o.name, media = o.media, icons = o.icons, logo = o.logo, font = o.font,
        themes = o.themes, order = o.order, theme = o.theme, scale = 1,
        places = o.places or function() return nil end,
        texts = o.texts or {},
        painted = setmetatable({}, { __mode = "k" }),
        skinned = setmetatable({}, { __mode = "k" }),
        cold = setmetatable({}, { __mode = "k" }),
        lines = setmetatable({}, { __mode = "k" }),
        windows = {}, floating = {}, measured = {}, draws = {},
        buttons = setmetatable({}, { __mode = "k" }),
    }, Lib.mt)
    -- Load the font file now, so the first text can be measured
    ui.preload = UIParent:CreateFontString(nil, "BACKGROUND")
    ui.preload:SetFont(ui.font, 13, "")
    ui.preload:SetText(o.name)
    ui.preload:Hide()
    -- The new scale counts from the next frame on
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("UI_SCALE_CHANGED")
    watch:RegisterEvent("DISPLAY_SIZE_CHANGED")
    watch:SetScript("OnEvent", function() C_Timer.After(0, function() ui:Sharpen() end) end)
    return ui
end

-- ─── Theme and scale ────────────────────────────────────────────────────

function M:Theme() return self.themes[self.theme] end

function M:SetTheme(key)
    if not self.themes[key] or key == self.theme then return false end
    self.theme = key
    self:Repaint()
    self:Redraw()
    return true
end

-- Every window keeps its place on the screen
function M:SetScale(scale)
    scale = math.max(Lib.MIN_SCALE, math.min(Lib.MAX_SCALE, tonumber(scale) or 1))
    if scale == self.scale then return false end
    self.scale = scale
    for _, f in ipairs(self.windows) do f:ApplyScale() end
    for _, f in ipairs(self.floating) do f:SetScale(scale) end
    self:Sharpen()
    self:Redraw()
    return true
end

-- Another font for every text made from now on: call it before the first window. A file the
-- client does not have changes nothing. anywhere: lines may break inside a word, for
-- languages without spaces. Returns whether it is the font now.
function M:SetFont(file, anywhere)
    local ok, done = pcall(self.preload.SetFont, self.preload, file, 13, "")
    if not ok or done == false then
        self.preload:SetFont(self.font, 13, "")
        return false
    end
    self.font, self.anywhere = file, anywhere and true or false
    return true
end

-- One text in another font (a language's own name, say); nil: back to the usual one
function M:TextFont(fs, file)
    file = file or self.font
    if fs.fontFile == file then return end
    local ok, done = pcall(fs.SetFont, fs, file, fs.fontSize or 13, "")
    if not ok or done == false then
        fs:SetFont(self.font, fs.fontSize or 13, "")
        file = self.font
    end
    fs.fontFile = file
end

-- ─── Drawing again ──────────────────────────────────────────────────────

-- fn() lays out what depends on text sizes; called whenever those may be new
function M:OnDraw(fn) self.draws[#self.draws + 1] = fn end

-- Widgets whose size follows their text: w:Measure()
function M:Remeasure()
    for _, w in ipairs(self.measured) do
        if w:IsVisible() then w:Measure() end
    end
end

function M:Redraw()
    self:Remeasure()
    for _, fn in ipairs(self.draws) do Lib.Call(fn) end
end

-- ─── Extras on buttons ──────────────────────────────────────────────────

-- fn(button) for every text button (ui:Button), the ones there now and every later
-- one; for extras such as seasonal snow. nil takes it away (nothing is undone).
function M:SetButtonDecor(fn)
    self.decor = fn
    self:ApplyButtonDecor()
end

-- fn once more for every button, e.g. after the addon's setting changed
function M:ApplyButtonDecor()
    if not self.decor then return end
    for b in pairs(self.buttons) do Lib.Call(self.decor, b) end
end
