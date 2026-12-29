local _, V3 = ...

local texts, flavorTexts = {}, {}

function V3.AddTexts(locale, strings)
    local t = texts[locale]
    if not t then t = {}; texts[locale] = t end
    for k, v in pairs(strings) do t[k] = v == true and k or v end
end

function V3.AddFlavorTexts(flavor, locale, strings)
    if flavor ~= V3.flavor then return end
    local t = flavorTexts[locale]
    if not t then t = {}; flavorTexts[locale] = t end
    for k, v in pairs(strings) do t[k] = v end
end

local Locale = {}
V3.Locale = Locale

Locale.LANGUAGES = {
    { "enUS", "English" },
    { "deDE", "Deutsch" },
    { "esES", "Español (España)" },
    { "esMX", "Español (México)" },
    { "frFR", "Français" },
    { "itIT", "Italiano" },
    { "ptBR", "Português (Brasil)" },
    { "ruRU", "Русский" },
    { "koKR", "한국어" },
    { "zhCN", "简体中文" },
    { "zhTW", "繁體中文" },
}

local FALLBACK = { esES = "esMX" }

local client = GetLocale() or "enUS"
if client == "enGB" then client = "enUS" end
local current = client

function Locale.Client() return client end
function Locale.Current() return current end

function Locale.Available()
    local t = {}
    for _, l in ipairs(Locale.LANGUAGES) do
        if texts[l[1]] then t[#t + 1] = l end
    end
    return t
end

function Locale.Name(code)
    for _, l in ipairs(Locale.LANGUAGES) do
        if l[1] == code then return l[2] end
    end
    return code
end

local FONTS = { koKR = "Fonts\\2002.TTF", zhCN = "Fonts\\ARKai_T.ttf", zhTW = "Fonts\\ARHei.ttf" }
Locale.FONTS = FONTS

function Locale.Font(code) return FONTS[code] end

function Locale.WindowFont()
    local code = FONTS[current] and current or client
    return FONTS[code], code == "zhCN" or code == "zhTW"
end

function Locale.Resolve(code)
    for _, l in ipairs(Locale.LANGUAGES) do
        if l[1] == code then return code end
    end
    return client
end

function Locale.Set(code)
    current = Locale.Resolve(code)
    return current
end

function Locale.Translations(key)
    local t = {}
    for _, strings in pairs(texts) do
        if strings[key] then t[#t + 1] = strings[key] end
    end
    return t
end

local function pick(t, locale, key)
    t = locale and t[locale]
    return t and t[key]
end

V3.L = setmetatable({}, { __index = function(_, key)
    local fallback = FALLBACK[current]
    return pick(flavorTexts, current, key) or pick(flavorTexts, fallback, key)
        or pick(texts, current, key) or pick(texts, fallback, key)
        or pick(flavorTexts, "enUS", key) or pick(texts, "enUS", key)
        or key
end })
local L = V3.L

function V3.FormatDate(ts)
    if not ts then return "-" end
    return date(L["%d.%m.%Y"], ts)
end
function V3.FormatDateTime(ts)
    if not ts then return "-" end
    return date(L["%d.%m. %H:%M"], ts)
end

V3.WhenOpen(function() Locale.Set(V3.Settings.Get("look.language")) end)
