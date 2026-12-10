local _, V3 = ...

local Reasons = {}
V3.Reasons = Reasons

Reasons.IMPORTED = "Imported from ignore list"

local builtin = { [Reasons.IMPORTED] = true }
for _, r in ipairs(V3.DEFAULTS["data.reasons"]) do builtin[r] = true end

function Reasons.IsBuiltin(reason) return builtin[reason] == true end

function Reasons.Text(reason)
    if reason and builtin[reason] then return V3.L[reason] end
    return reason
end

function Reasons.Key(text)
    if type(text) ~= "string" then return "" end
    local t = text:match("^%s*(.-)%s*$")
    if builtin[t] then return t end
    for key in pairs(builtin) do
        for _, v in ipairs(V3.Locale.Translations(key)) do
            if v == t then return key end
        end
    end
    return t
end

function Reasons.Presets() return V3.Settings.Get("data.reasons") end
