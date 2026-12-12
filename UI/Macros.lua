local _, V3 = ...

local Macros = {}
V3.Macros = Macros

Macros.LIST = {
    { name = "NBK Add", body = "/nbk target add", title = "Target onto the blacklist", text = "On it already: its card opens." },
    { name = "NBK Remove", body = "/nbk target remove", title = "Target off the blacklist", text = "With undo in the history." },
    { name = "NBK Remember", body = "/nbk target remember", title = "Remember the target", text = "On the list already: it opens.",
        shown = function() return V3.Remember ~= nil end },
    { name = "NBK Window", body = "/nbk", title = "Open and close NBK", text = "The main window." },
}

local ICON, ICON_ID = "INV_Misc_QuestionMark", 134400

function Macros.Place(m)
    if InCombatLockdown() then return false, "combat" end
    if type(GetMacroIndexByName) ~= "function" or type(CreateMacro) ~= "function" then return false, "error" end
    local index = GetMacroIndexByName(m.name) or 0
    if index > 0 then

        pcall(EditMacro, index, m.name, nil, m.body)
    else
        local account = GetNumMacros()
        if account >= (MAX_ACCOUNT_MACROS or 120) then return false, "full" end
        local ok, made = pcall(CreateMacro, m.name, ICON, m.body, nil)
        if not ok or not made or made == 0 then ok, made = pcall(CreateMacro, m.name, ICON_ID, m.body, nil) end
        index = ok and made or 0
        if not index or index == 0 then return false, "error" end
    end
    PickupMacro(index)
    return true
end

function Macros.OpenWindow()
    if InCombatLockdown() then V3.Print(V3.L["Not in combat."]) return end
    if type(ShowMacroFrame) == "function" then pcall(ShowMacroFrame) end
end

local SAY = { combat = "Not in combat.", full = "Your account macros are full: delete one in /macro first.", error = "The game made no macro." }

local function place(m)
    local L = V3.L
    local ok, why = Macros.Place(m)
    if ok then V3.Print(L["Macro %s on the mouse: drop it on an action bar."]:format(m.name))
    else V3.Print(L[SAY[why]]) end
end

local options = {}
for _, m in ipairs(Macros.LIST) do
    options[#options + 1] = { type = "button", name = m.title, text = m.text, label = "Onto the bar", run = function() place(m) end,
        shown = m.shown, words = "macro key bind target" }
end
options[#options + 1] = { type = "button", name = "The game's macros", text = "Where you change or delete them (/macro).", label = "Open",
    run = Macros.OpenWindow, words = "macro" }
V3.Options.AddGroup("data", { name = "Macros", order = 25, options = options })
