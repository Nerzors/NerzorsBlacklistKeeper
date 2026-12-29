local _, V3 = ...
local S = V3.Settings

local Options = { pages = {} }
V3.Options = Options

local function page(key, name, icon, text, line)
    local p = { key = key, name = name, icon = icon, text = text, line = line, groups = {} }
    Options.pages[#Options.pages + 1] = p
    return p
end
function Options.Page(key)
    for _, p in ipairs(Options.pages) do if p.key == key then return p end end
end
function Options.AddGroup(key, group)
    local p = Options.Page(key)
    group.page, group.order = p, group.order or (#p.groups + 1) * 10
    for _, x in ipairs(group.options) do x.group, x.page = group, p end
    p.groups[#p.groups + 1] = group
    table.sort(p.groups, function(a, b) return a.order < b.order end)
end
local function add(key, name, options, o)
    o = o or {}
    o.name, o.options = name, options
    Options.AddGroup(key, o)
end

local function sw(set, name, text, x) x = x or {}; x.type, x.set, x.name, x.text = "switch", set, name, text; return x end
local function sel(set, name, text, choices, x) x = x or {}; x.type, x.set, x.name, x.text, x.choices = "select", set, name, text, choices; return x end
local function btn(name, text, label, run, x) x = x or {}; x.type, x.name, x.text, x.label, x.run = "button", name, text, label, run; return x end

local OWN = setmetatable({ Text = function(text) return V3.L[text] end }, { __index = S })

function Options.Source(o)
    if o.source then return o.source end
    if o.group and o.group.source then return o.group.source end
    return o.page and o.page.source or OWN
end
function Options.Text(o, text) return Options.Source(o).Text(text) end

page("start", "Start", "nav-home", "How NBK is set up, at a glance.")
page("modules", "Modules", "nav-modules", "What you don't need you switch off. It counts after reloading; your data stays.", true)
page("warn", "Warnings", "nav-warn", "When and how NBK speaks up.")
page("chat", "Chat & requests", "nav-chat", "Whom and what you don't want to read any more.")
page("ignore", "Ignore list", "nav-ignore", "How the blacklist and the game's ignore list work together.")
page("people", "Remember & groups", "nav-remember", "Players you want to find again.", true)
page("look", "Look", "nav-look", "Windows and lists. The main window shows every change at once.")
page("tip", "Tooltip", "nav-tooltip", "What you see when you point at a listed player.", true)
page("sync", "Sync", "nav-sync", "Share entries with friends and your guild.")
page("data", "Data", "nav-data", "Reasons, backup and clean-up.")

do
    local M, list = V3.Modules, {}
    for _, m in ipairs(M.LIST) do
        list[#list + 1] = { type = "module", module = m, name = m.name, text = m.text,
            dep = function() return M.Installed(m) end,
            tag = function()
                if not M.Here(m) then return "Only on Retail and WoW: Forever" end
                if not M.Installed(m) then return "Not installed" end
                if M.On(m) ~= M.Loaded(m) then return M.On(m) and "On after reloading" or "Off after reloading" end
            end }
    end
    add("modules", "Modules", list)
end

local function sounds()
    local t = {}
    for i, name in ipairs(V3.SOUNDS) do t[i] = { name, name } end
    return t
end

add("warn", "In your group", {
    sw("warn.group", "Warn when a listed player is in my group", "When you join, and when someone joins you."),
    sw("warn.popup", "As a window", "With name and reason. In combat it waits until the fight is over.", { dep = "warn.group" }),
    sw("warn.popupEnter", "Enter closes the window", "Off: it can pop up while you type, and Enter must not close it unread.", { dep = "warn.popup", exp = true }),
    sw("warn.chat", "In the chat", "A line only you see.", { dep = "warn.group" }),
    sw("warn.sound", "With a sound", "Plays the chosen sound once.", { dep = "warn.group" }),
    sel("warn.soundFile", "Warning sound", "Chosen: plays it.", sounds, { dep = "warn.sound", onChange = function(v) V3.PlaySound(v) end }),
})
add("warn", "Guilds on your blacklist", {
    sw("guilds.tooltip", "In the tooltip", "A line under a player of such a guild."),
    sw("guilds.warn", "Warn about members in my group", "As for players, once the game tells their guild.", { dep = "warn.group" }),
    sw("guilds.decline", "Decline invites into such a guild", "NBK declines them for you."),
    sw("guilds.who", "Mark them in the /who list", "Their rows turn red."),
})
add("warn", "In the /who list", {
    sw("who.players", "Mark listed and remembered players", "Red when on your blacklist, green when remembered."),
})
add("warn", "New names", {
    sw("names.askRename", "Ask when a player has a new name", "NBK knows a character by its ID, also after a rename. Never in combat.", { words = "rename" }),
})

add("chat", "Muting", {
    sw("mute.hide", "Hide messages of muted players", "Players on your blacklist who are muted.", { words = "mute" }),
    sw("mute.new", "Mute new entries", "Can be changed for every player.", { words = "mute" }),
    sw("mute.whisperHint", "Tell me when a listed player whispers", "A line in the chat, once per player and session.", { exp = true }),
    sw("mute.mark", "Mark listed players in the chat", "[BL] before players on your blacklist, a star before remembered ones. Clicking the name still works.",
        { shown = function() return V3.Mute.CanMark() end }),
})

local function request(set, name, text)
    return sw(set, name, text, { words = "Decline requests", shown = function() return V3.Requests.CanDecline(set) end })
end
add("chat", "Decline requests of muted players", {
    request("requests.trade", "Trade", "NBK declines it for you. What you start yourself always comes through."),
    request("requests.party", "Group invites", "Not those of the group finder."),
    request("requests.duel", "Duels", "Pet battles, too."),
    request("requests.guild", "Guild invites", "NBK declines them for you."),
})

local ignore = { shown = function() return V3.Ignore.Available() end }
add("ignore", "From the game onto the blacklist", {
    sw("ignore.ask", "Ask when I ignore someone", "Whether the player should go on the blacklist, too.", { dep = "!ignore.autoImport" }),
    sw("ignore.autoImport", "Always take ignored players over", "Without asking, at login and with every change.", { words = "automatically" }),
    btn("Import from the ignore list now", "You choose whom first.", "Import...", function() V3.Tools.FromIgnore() end),
}, ignore)
add("ignore", "From the blacklist into the game", {
    sw("ignore.autoIgnore", "Also ignore muted players in the game", "The game's list holds 50 players only."),
}, { shown = ignore.shown })

local function themes()
    local t = { { "auto", "Automatic (this client's own)" } }
    for _, key in ipairs(V3.THEME_ORDER) do t[#t + 1] = { key, V3.THEMES[key].label } end
    return t
end
local function languages()
    local t = { { "auto", "Automatic" } }
    for _, l in ipairs(V3.Locale.Available()) do t[#t + 1] = { l[1], l[2], V3.Locale.Font(l[1]) } end
    return t
end
local function pages()
    local t = {}
    for _, p in ipairs(V3.Main.Pages()) do t[#t + 1] = { p.key, p.name } end
    t[#t + 1] = { "last", "Last page" }
    return t
end

add("look", "Window", {
    sel("look.theme", "Theme", "Colours of all NBK windows.", themes, { words = "colour design" }),
    { type = "range", set = "look.scale", name = "Window size", text = "Counts when you let go of the slider.", min = 0.8, max = 1.3, step = 0.05, unit = "%", words = "scale" },
    sel("look.language", "Language", "Counts after reloading. Names of classes and zones stay in the game's language.", languages,
        { onChange = function(v) V3.AskReload(v) end }),
    sel("look.nav", "Navigation", "Where the pages are in the main window.", { { "side", "Side" }, { "top", "Top" } }, { words = "sidebar tabs" }),
    sw("look.navSmall", "Collapse the sidebar", "Icons only. Also at the bottom of the sidebar.", { dep = function() return S.Get("look.nav") ~= "top" end }),
    sel("look.startPage", "Show when opening", "The first time in a session; after that, where you were.", pages, { words = "start page tab" }),
    sw("look.minimap", "Minimap icon", "Left-click: the window, right-click: a menu."),
    sw("look.stats", "Statistics page", "In the main window. It only counts what NBK keeps anyway.", { words = "numbers charts" }),
    sw("look.seasonal", "Christmas decoration in December", "Snow on the main window and its buttons, by itself from 1 to 31 December.", { words = "snow winter seasonal" }),
})
add("look", "Streaming", {
    sw("look.streamer", "Streamer mode", "Names show their first letter only, notes are hidden. Also with /nbk streamer.", { words = "stream hide names" }),
})
add("look", "Player card", {
    sel("look.card", "Player card", "Opens when you click a player.", { { "dock", "In the window" }, { "own", "Own window" } }, { words = "details" }),
    sw("card.instant", "Save changes at once", "Off: changes count with \"Save\", and can be undone."),
    { type = "flags", name = "More fields when adding", text = "Reason and notes are always there.", flags = {
        { "add.class", "Class" }, { "add.role", "Role" }, { "add.mute", "Mute chat" }, { "add.pin", "Pin" },
        { "add.share", "May be shared", function() return V3.Sync ~= nil end } } },
    sw("add.raid", "Suggest raid members, too", "Target and group always.", { exp = true }),
})
add("look", "Blacklist", {
    sel("list.class", "Show the class as", "", { { "icon", "Icon" }, { "name", "Name" } }),
    sel("list.iconStyle", "Icon style", "", { { "classic", "Classic" }, { "midnight", "Midnight" } }, { dep = function() return S.Get("list.class") == "icon" end }),
    sw("list.classColor", "Names in the colour of their class", ""),
    sw("list.oneColumn", "Name and realm in one column", "", { shown = function() return V3.flavor ~= "forever" end }),
    sw("list.zone", "Column Zone", "Where you added the player."),
    sw("list.added", "Column Added", "When you added them."),
    sw("list.seen", "Column Last seen", "With the number of encounters."),
    sw("list.askRemove", "Ask before every removal", "Without it a removal can be undone in the footer.", { exp = true }),
})

add("tip", "In the player tooltip", {
    sw("tooltip.enabled", "Show blacklist information", "Everything below goes with it."),
    sw("tooltip.reason", "Reason", "", { dep = "tooltip.enabled" }),
    sw("tooltip.notes", "Notes", "", { dep = "tooltip.enabled" }),
    sw("tooltip.zone", "Zone where it was added", "", { dep = "tooltip.enabled" }),
    sw("tooltip.encounters", "Encounters", "", { dep = "tooltip.enabled" }),
    sw("tooltip.mute", "Muted mark", "", { dep = "tooltip.enabled" }),
    sw("tooltip.pin", "Pinned mark", "", { dep = "tooltip.enabled" }),
})

local MONTHS = { { 1, "1 month" }, { 3, "3 months" }, { 6, "6 months" }, { 12, "12 months" }, { 24, "24 months" } }
add("data", "Your reasons", {
    { type = "list", set = "data.reasons", name = "Reasons to choose from", text = "When you add a player. NBK's own are translated.", hint = "Own reason...", words = "presets" },
})
local function tools(fn) return function() V3.Tools[fn]() end end
add("data", "Backup", {
    btn("Export list", "To back up or pass on.", "Export...", tools("Export"), { words = "backup" }),
    btn("Import list", "Adds to your list or replaces it.", "Import...", tools("Import"), { words = "backup" }),

    btn("Take over from NBK 2", "Blacklist, lists and settings. What NBK 3.0 already has stays.", "Take over...",
        function() V3.TakeoverUI.Open("settings") end, { words = "NBK 2 old version import", shown = function() return V3.Takeover.Available() end }),
})
add("data", "Clean-up", {
    sw("data.cleanup", "Remove old entries at login", "Pinned ones stay. One run, to restore in the history.", { words = "cleanup" }),
    sel("data.cleanupMonths", "Older than", "Also for \"Clean up now\".", MONTHS),
    btn("Entries a clean-up would remove", "On the blacklist, where you can pin the ones to keep.", "Show", tools("ShowStale"), { words = "cleanup" }),
    btn("Clean up now", "Asks first.", "Clean up...", tools("Cleanup"), { words = "cleanup" }),
    sw("data.cleanupIgnores", "Lift NBK's own ignores, too", "Also with \"Delete everything\" and importing to replace.", { exp = true }),
})
add("data", "Removing and restoring", {
    { type = "range", set = "data.historySize", name = "Removals kept to restore", text = "In the history of the blacklist.", min = 5, max = 25, step = 1, exp = true, words = "undo history" },
    btn("Delete the whole blacklist", "Asks first. Can be restored in the history.", "Delete...", tools("Clear"), { danger = true }),
})

function Options.All()
    local t = {}
    for _, p in ipairs(Options.pages) do
        for _, g in ipairs(p.groups) do
            for _, x in ipairs(g.options) do t[#t + 1] = x end
        end
    end
    return t
end

function Options.Choices(x)
    local list = type(x.choices) == "function" and x.choices() or x.choices
    local t = {}
    for i, c in ipairs(list) do t[i] = { c[1], Options.Text(x, c[2]), c[3] } end
    return t
end

local function flags(x)
    local t = {}
    for _, f in ipairs(x.flags) do if not f[3] or f[3]() then t[#t + 1] = f end end
    return t
end
Options.Flags = flags

function Options.Exists(x)
    return (not x.shown or x.shown() ~= false) and (not x.group.shown or x.group.shown() ~= false)
end

function Options.Changed(x)
    local from = Options.Source(x)
    if not x.set and not x.flags then return false end
    if x.type == "flags" then
        for _, f in ipairs(flags(x)) do if from.IsChanged(f[1]) then return true end end
        return false
    end
    return from.IsChanged(x.set)
end
function Options.Reset(x)
    local from = Options.Source(x)
    if x.type == "flags" then for _, f in ipairs(flags(x)) do from.Reset(f[1]) end
    elseif x.set then from.Reset(x.set) end
end

local function byId(id)
    for _, x in ipairs(Options.All()) do if x.set == id then return x end end
end

function Options.Enabled(x)
    local d = x.dep
    if not d then return true end
    if type(d) == "function" then return d() and true or false end
    local off = d:sub(1, 1) == "!"
    local id = off and d:sub(2) or d
    local on = Options.Source(x).Get(id)
    if off then return not on end
    local p = byId(id)
    return on and (not p or Options.Enabled(p)) and true or false
end

function Options.Search(query)
    local Search = V3.Search
    local matches = Search.Compile(query)
    if not matches then return {} end
    local hits = {}
    for _, x in ipairs(Options.All()) do
        local L = Options.Source(x).Text
        local t = { L(x.name), x.text ~= "" and L(x.text) or "", x.words and L(x.words) or "", x.words or "", L(x.group.name), L(x.page.name) }
        if x.choices then for _, c in ipairs(Options.Choices(x)) do t[#t + 1] = c[2] end end
        if x.flags then for _, f in ipairs(flags(x)) do t[#t + 1] = L(f[2]) end end
        if Options.Exists(x) and matches(Search.Fold(table.concat(t, "\n"))) then hits[#hits + 1] = x end
    end
    return hits
end
