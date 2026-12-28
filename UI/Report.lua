local _, V3 = ...
local Names, Classes = V3.Names, V3.Classes

local function shown(entry) return Names.Display(entry.name, entry.realm, Classes.Hex(entry.class)) end

V3.On("BLACKLIST_ADDED", function(_, entry, why)
    local L = V3.L
    if why == "user" then V3.Print(L["added %s"]:format(shown(entry))) end
end)

V3.On("FOREIGN_ADDED", function(title, count, entry)
    local L = V3.L
    if count == 1 then V3.Print(L["%s put %s on your blacklist."]:format(title, shown(entry)))
    else V3.Print(L["%s put %d players on your blacklist."]:format(title, count)) end
end)

V3.On("BLACKLIST_REMOVED", function(_, entry, info)
    if info.why == "user" and not info.run then V3.Print(V3.L["removed %s"]:format(shown(entry))) end
end)

V3.On("IGNORE_IMPORTED", function(entries, how)
    local L = V3.L
    if how == "ask" then
        for _, entry in ipairs(entries) do V3.Print(L["added %s"]:format(shown(entry))) end
    elseif how == "auto" then
        if #entries > 0 then V3.Print(L["Put on the blacklist automatically from your ignore list: %d"]:format(#entries)) end
    elseif how ~= "list" then
        V3.Print(L["Imported %d player(s) from the ignore list."]:format(#entries))
    end
end)

V3.On("IGNORE_REMOVED", function(count, gone, how)
    if how == "list" then return end
    local L = V3.L
    V3.Print(L["Removed from the ignore list: %d"]:format(count))
    if gone > 0 then V3.Print(L["Removed from the blacklist: %d"]:format(gone)) end
end)

local RED = "|cffff5555%s|r"
V3.On("IGNORE_FULL", function()
    V3.Print(RED:format(V3.L["Your ignore list is full - those players stay on the blacklist, but the game won't ignore them."]))
end)
V3.On("IGNORE_REFUSED", function(name, realm)
    V3.Print(RED:format(V3.L["Could not ignore %s - the game didn't accept the name."]:format(Names.Display(name, realm))))
end)

V3.On("IGNORE_DELETED", function(fulls)
    local L = V3.L
    for _, full in ipairs(fulls) do
        V3.Print(L["%s no longer exists - the game removed it from your ignore list."]:format(full))
    end
end)

V3.On("IGNORE_ASK_OFF", function()
    V3.Print(V3.L["NBK won't ask any more. You can turn the question back on under Settings > Ignore list."])
end)

V3.On("CLEANUP_DONE", function(n, months)
    V3.Print(V3.L["Auto-cleanup: removed %d stale entries (older than %d months)."]:format(n, months))
end)
