local _, V3 = ...
local ui, Main, Blacklist, History, Cleanup = V3.UI, V3.Main, V3.Blacklist, V3.History, V3.Cleanup

local Tools = {}
V3.Tools = Tools

function Tools.Export(keys) V3.ExchangeWindow:Open("export", keys) end
function Tools.Import() V3.ExchangeWindow:Open("import") end

local function nothing(id, title, text) ui:Confirm({ id = id, title = title, text = text, yes = false, no = V3.L["OK"] }) end

local function undoRun()
    local n = History.RestoreRun()
    return V3.L["Restored: %d"]:format(n)
end

function Tools.ShowStale() Main:Open("blacklist", { filter = "stale" }) end

function Tools.Cleanup(here)
    local L, months = V3.L, Cleanup.Months()
    local n, age = #Cleanup.Stale(months), Cleanup.Age(months)
    if n == 0 then return nothing("cleanup", L["Clean up"], L["No entry is older than %s."]:format(age)) end
    ui:Confirm({
        id = "cleanup", title = L["Clean up"], danger = true, yes = L["Remove"], no = L["Cancel"],
        text = (n == 1 and L["Remove 1 entry older than %s?"]:format(age) or L["Remove %d entries older than %s?"]:format(n, age))
            .. "\n\n" .. L["Pinned entries stay. You can restore all of them in the history."],
        extra = L["Show them"], onExtra = not here and Tools.ShowStale or nil,
        onYes = function()
            local gone = Cleanup.Prune(months, "cleanup")
            Main:Open("blacklist")
            Main:Say(L["Cleaned up: %d removed"]:format(gone), undoRun)
        end,
    })
end

function Tools.Clear()
    local L, n = V3.L, Blacklist.Count()
    if n == 0 then return nothing("clear", L["Delete everything"], L["Your blacklist is empty."]) end
    ui:Confirm({
        id = "clear", title = L["Delete everything"], danger = true, yes = L["Delete everything"], no = L["Cancel"],
        text = (n == 1 and L["Delete the one entry of your blacklist?"] or L["Delete all %d entries of your blacklist?"]:format(n))
            .. "\n\n" .. L["Pinned ones, too. Until the next clean-up you can restore them in the history."],
        onYes = function()
            local gone = Blacklist.Clear()
            Main:Open("blacklist")
            Main:Say(L["Blacklist deleted: %d entries"]:format(gone), undoRun)
        end,
    })
end

function Tools.FromIgnore() Main:Open("ignore", { filter = "new", all = true }) end

function Tools.Menu(anchor)
    local L, empty = V3.L, Blacklist.Count() == 0
    local items = {
        { text = L["Export..."], onClick = function() Tools.Export() end, disabled = empty },
        { text = L["Import..."], onClick = Tools.Import },
    }

    if V3.Sync then items[#items + 1] = { text = L["Share..."], onClick = function() V3.Sync.Window("blacklist") end, disabled = empty } end
    for _, x in ipairs({
        { separator = true },
        { text = L["Clean up..."], onClick = function() Tools.Cleanup() end, disabled = empty },
        { text = L["Delete everything..."], onClick = Tools.Clear, danger = true, disabled = empty },
    }) do items[#items + 1] = x end
    ui:Menu(anchor, items, 200)
end
