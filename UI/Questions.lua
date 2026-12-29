local _, V3 = ...
local ui = V3.UI

V3.On("IGNORE_ASK", function(full, answer)
    local L = V3.L
    ui:Confirm({
        id = "ignoreAsk", title = L["Ignore list"],
        text = L["You ignored %s. Put them on your blacklist too?"]:format(full),
        check = L["Don't ask again"],
        onYes = function(stop) answer(true, stop) end,
        onNo = function(stop) answer(false, stop) end,
    })
end)

local function renameText(q)
    local L = V3.L
    if q.list == "remember" then
        return q.merge and L["%s, whom you remember, is now called %s, whom you remember, too. Make one entry of the two?"]
            or L["%s, whom you remember, is now called %s. Use the new name?"]
    end
    return q.merge and L["%s on your blacklist is now called %s, who is on it, too. Make one entry of the two?"]
        or L["%s on your blacklist is now called %s. Use the new name?"]
end
V3.On("RENAME_ASK", function(q, answer)
    local L, Names = V3.L, V3.Names
    local old = Names.Display(q.entry.name, q.entry.realm, V3.Classes.Hex(q.entry.class))
    ui:Confirm({
        id = "rename", title = L["New name"],
        text = renameText(q):format(old, Names.Display(q.name, q.realm)),

        enter = false,
        onYes = function() answer(true) end,
        onNo = function() answer(false) end,
    })
end)

local secure
local why = {}

function V3.SecureReload(button, before)
    if InCombatLockdown() then return nil end
    local ok, b = pcall(CreateFrame, "Button", nil, button, "SecureActionButtonTemplate")
    if not ok or not b then return nil end
    b:SetAllPoints(button)
    b:SetFrameLevel(button:GetFrameLevel() + 5)

    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", "/reload")
    if before then b:SetScript("PreClick", function() before() end) end

    for _, s in ipairs({ "OnEnter", "OnLeave" }) do
        b:SetScript(s, function() local fn = button:GetScript(s); if fn then fn(button) end end)
    end
    return b
end

local function over(button)
    if not secure then secure = V3.SecureReload(button) end
end

local function open() local q = ui.confirms and ui.confirms.reload; return q and q:IsShown() and q end

local function ask()
    local L, t = V3.L, {}
    if why.language then t[#t + 1] = L["NBK speaks %s after reloading the interface."]:format(V3.Locale.Name(why.language)) end
    if why.modules then t[#t + 1] = L["Switched modules count after reloading the interface."] end
    if #t == 0 then
        local q = open()
        if q then q:Hide() end
        return
    end
    if InCombatLockdown() then return end
    t[#t + 1] = L["Reload now?"]

    local keep = why
    local f = ui:Confirm({
        id = "reload", title = L["Reload the interface"], yes = L["Reload now"], no = L["Later"], text = table.concat(t, " "),
        font = why.language and V3.Locale.Font(why.language),
        onYes = function() why = {}; V3.Print(L["Type /reload to finish."]) end,
        onNo = function() why = {} end,
    })
    why = keep
    over(f.yes)
end

function V3.AskReload(code)
    if code == nil then
        why.modules = V3.Modules.Pending() > 0 or nil
    else
        local wanted = V3.Locale.Resolve(code)
        why.language = wanted ~= V3.Locale.Current() and wanted or nil
    end
    ask()
end

V3.OnGame("PLAYER_REGEN_DISABLED", function()
    local q = open()
    if not q then return end
    local w = why
    q:Hide()
    why = w
end)
V3.OnGame("PLAYER_REGEN_ENABLED", ask)

V3.On("PLAYER_CHECKED", function(key, exists)
    if exists ~= false then return end
    local L, Names = V3.L, V3.Names
    local entry, remembered = V3.Blacklist.Find(key), false
    if not entry and V3.Remember then entry, remembered = V3.Remember.Find(key), true end
    if not entry then return end
    local name = Names.Display(entry.name, entry.realm, V3.Classes.Hex(entry.class))
    ui:Confirm({
        id = "playerGone", title = L["Still there?"], danger = true, yes = L["Remove"],
        text = (remembered and L["%s no longer exists, says the game. Remove them from Remember?"]
            or L["%s no longer exists, says the game. Remove them from your blacklist?"]):format(name),
        onYes = function()
            if remembered then V3.Remember.Remove({ key }) else V3.Ignore.ForgetDeleted({ key }) end
        end,
    })
end)

V3.On("IGNORE_DELETED", function(_, keys)
    if #keys == 0 then return end
    local L = V3.L
    ui:Confirm({
        id = "ignoreDeleted", title = L["Ignore list"], danger = true, yes = L["Remove"],
        text = L["Characters that no longer exist are still on your blacklist: %d. Remove them from the blacklist?"]:format(#keys),
        onYes = function() V3.Ignore.ForgetDeleted(keys) end,
    })
end)

V3.On("FOREIGN_ASK", function(title, count, answer)
    local L = V3.L
    ui:Confirm({
        id = "foreign", title = L["Another addon"], yes = L["Allow"], no = L["Later"], extra = L["Don't allow"],
        text = L["%s wants to put players on your blacklist (now: %d). Allow that? You can change it on the addon's page in the settings."]:format(title, count),
        enter = false,
        onYes = function() answer(true) end,
        onExtra = function() answer(false) end,
        onNo = function() answer(nil) end,
    })
end)
