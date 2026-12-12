local _, V3 = ...
local Lib = LibStub("NerzorsUILib-2.0")

V3.THEMES = {
    aegis = Lib.Theme({ label = "Aegis", base = "#100d22", panel = "#191535", elev = "#221c45", hover = "#2d2558", line = "#4a3d7a",
        text = "#f0ebff", muted = "#aea6cf", accent = "#e2b04a", inv = "#171002" }),
    nerzors = Lib.Theme({ label = "Nerzors", base = "#0e1419", panel = "#161e26", elev = "#1d2731", hover = "#243240", line = "#2a3744",
        text = "#e6edf3", muted = "#8b9aa8", accent = "#48a8dc", inv = "#0e1419" }),
    midnight = Lib.Theme({ label = "Midnight", base = "#0d0a14", panel = "#15101e", elev = "#1d1628", hover = "#281e36", line = "#3a2d4a",

        text = "#ece6f3", muted = "#9b8fb0", accent = "#c45aeb", inv = "#0d0a14" }),
    forever = Lib.Theme({ label = "Forever∞", base = "#0e101a", panel = "#141824", elev = "#161d30", hover = "#203148", line = "#285a64",
        text = "#eae9e1", muted = "#969eb2", accent = "#d6b884", inv = "#0c1a24" }),

    blizz = Lib.Theme({ label = "ModernBlizz", base = "#120f0b", panel = "#d4a64a", elev = "#0f0c09", hover = "#d4a64a", line = "#5a4628",
        text = "#f2e8d5", muted = "#b3a589", accent = "#d4a64a", inv = "#120f0b",
        closeBg = "#5a1612", closeHover = "#7a1f19", closeEdge = "#c9a14a", closeIcon = "#e8c46a",
        alpha = { panel = 0.07, hover = 0.18, elev = 0.7, base = 0.7, line = 0.8 },
        skin = {
            path = "Interface\\AddOns\\" .. V3.name .. "\\Media\\ModernBlizz\\",
            bg = "NBKModernMainBG.tga",
            corner = { TOPLEFT = "NBKModernCornerTopLeft.tga", TOPRIGHT = "NBKModernCornerTopRight.tga",
                BOTTOMLEFT = "NBKModernCornerBottomLeft.tga", BOTTOMRIGHT = "NBKModernCornerBottomRight.tga" },
            line = { TOP = "NBKModernLineTop.tga", BOTTOM = "NBKModernLineBottom.tga",
                LEFT = "NBKModernLineLeft.tga", RIGHT = "NBKModernLineRight.tga" },
            small = { TOPLEFT = "NBKModernTooltipCornerTopLeft.tga", TOPRIGHT = "NBKModernTooltipCornerTopRight.tga",
                BOTTOMLEFT = "NBKModernTooltipCornerBottomLeft.tga", BOTTOMRIGHT = "NBKModernTooltipCornerBottomRight.tga" },
            fill = Lib.Hex("#1f1a14"), edge = Lib.Hex("#674f2c"),
        } }),
}
V3.THEME_ORDER = { "aegis", "nerzors", "midnight", "forever", "blizz" }

function V3.ThemeKey()
    local key = V3.Settings.Get("look.theme")
    if V3.THEMES[key] then return key end
    return V3.flavor == "forever" and "blizz" or "aegis"
end
