local _, V3 = ...

local PATH = "Interface\\AddOns\\" .. V3.name .. "\\"

V3.LOGO = PATH .. "Media\\Brand\\" .. (({ retail = "Logo", forever = "Logo_Forever" })[V3.flavor] or "Logo_Classic") .. ".tga"

V3.UI = LibStub("NerzorsUILib-2.0"):New({
    name   = "NBK",
    media  = PATH .. "Libs\\NerzorsUILib-2.0\\Media\\",
    icons  = PATH .. "Media\\Icons\\",
    logo   = V3.LOGO,
    font   = PATH .. "Media\\Fonts\\Nerzors.ttf",
    themes = V3.THEMES, order = V3.THEME_ORDER, theme = V3.ThemeKey(),
    places = function()
        local state = V3.db and V3.db.state
        if not state then return nil end
        if type(state.windows) ~= "table" then state.windows = {} end
        return state.windows
    end,
})

V3.WhenOpen(function()
    local L = V3.L

    local font, anywhere = V3.Locale.WindowFont()
    if font then V3.UI:SetFont(font, anywhere) end
    V3.UI.texts = { close = L["Close"], yes = L["Yes"], no = L["No"], copy = L["Press Ctrl+C to copy, Esc to close."] }
end)

function V3.ApplyLook()
    V3.UI:SetTheme(V3.ThemeKey())
    V3.UI:SetScale(V3.Settings.Get("look.scale"))
end
V3.WhenOpen(V3.ApplyLook)
V3.On("SETTING_CHANGED", function(id) if id == "look.theme" or id == "look.scale" then V3.ApplyLook() end end)
