local V3 = _G.NBK
if not V3 then return end
local ui, Main, Card, Actions, Messages, Words, S = V3.UI, V3.Main, V3.Card, V3.Actions, V3.Messages, V3.Words, V3.Settings

local SHOWN = 20

local function on() return S.Get("messages.enabled") end
local function newest(p) return p.list[#p.list] end

local function remove(keys)
    local L, gone = V3.L, Messages.Remove(keys)
    if #gone == 0 then return end
    Main:Say(#gone == 1 and L["Messages deleted: %s"]:format(Actions.Name(gone[1].player)) or L["Messages of %d players deleted"]:format(#gone),
        function() Messages.Put(gone) end)
end

local function clear()
    local L, n = V3.L, Messages.Total()
    if n == 0 then return ui:Confirm({ id = "messagesClear", title = L["Messages"], text = L["No message is kept."], yes = false, no = L["OK"] }) end
    ui:Confirm({
        id = "messagesClear", title = L["Messages"], danger = true, yes = L["Delete"], no = L["Cancel"],
        text = n == 1 and L["Delete the one kept message?"] or L["Delete all %d kept messages?"]:format(n),
        onYes = function() Messages.Clear() end,
    })
end

local SPEC = {
    key = "messages", title = "Messages",
    list = Messages.All,
    sort = { "last", true },
    columns = {
        { key = "name", text = "Name", width = 200, sort = "name", class = true, cell = function(p) return Actions.Name(p) end },
        { key = "count", text = "Messages", width = 104, drop = 2, desc = true, sort = function(p) return #p.list end, cell = function(p) return tostring(#p.list) end },
        { key = "last", text = "Last", width = 104, drop = 1, desc = true, sort = function(p) local m = newest(p); return m and m.at or 0 end,
            cell = function(p) local m = newest(p); return V3.FormatDate(m and m.at) end },
        { key = "text", text = "Last message", sort = function(p) local m = newest(p); return m and m.text or "" end,
            cell = function(p) local m = newest(p); return m and V3.Names.Note(m.text) or "" end },
    },
    rows = {
        { image = function() return "close" end, tip = function() return V3.L["Delete the messages"] end, onClick = function(key) remove({ key }) end },
    },
    bulk = function() return { { V3.L["Delete"], remove, true } } end,
    empty = { "nav-messages", "No messages", "Messages of muted players are kept here, so you can read them later." },
}

local function make(parent)
    local view = V3.ListPage(parent, SPEC)
    V3.On("MESSAGES_CHANGED", function() view:Dirty() end)
    return view
end

Main.AddPage({ key = "messages", order = 50, name = "Messages", icon = "nav-messages", shown = on, count = Messages.Count, make = make })
V3.On("MESSAGES_CHANGED", function() Main:Later() end)

Card.AddFinder(function(key) return Messages.Find(key) end)

Card.AddSection({
    key = "messages", order = 50, title = "Messages", pages = { "messages" },
    shown = function(who) return on() and Messages.Find(who.key) ~= nil end,
    listed = function(who) return Messages.Find(who.key) ~= nil end,
    summary = function(who) local p = Messages.Find(who.key); return p and tostring(#p.list) or nil end,
    link = function(who) return V3.L["Delete"], function() remove({ who.key }) end end,
    make = function(c) return { heads = {}, texts = {}, more = ui:Text(c, "", 12, "muted") } end,
    draw = function(p, at, who)
        local list = Messages.Find(who.key).list
        local n = 0
        for i = #list, math.max(1, #list - SHOWN + 1), -1 do
            n = n + 1
            local m = list[i]
            local head = p.heads[n] or ui:Text(at.parent, "", 12, "muted")
            local text = p.texts[n] or ui:Text(at.parent, "", 13, "text")
            p.heads[n], p.texts[n] = head, text
            at:Text(head, ("%s  %s"):format(V3.FormatDateTime(m.at), Messages.ChannelText(m)), 1)

            at:Text(text, Card.revealed and m.text or V3.Names.Note(m.text), 8)
        end
        local older = #list - n
        if older > 0 then at:Text(p.more, older == 1 and V3.L["1 older message"] or V3.L["%d older messages"]:format(older), 4) end
    end,
})

Actions.AddMenu(90, function(add, key)
    if on() and Messages.Find(key) then add(V3.L["Delete the messages"], function() remove({ key }) end) end
end)

local CHANNEL_TEXT = { SAY = "Say", YELL = "Yell", EMOTE = "Emote", PARTY = "Party", PARTY_LEADER = "Party leader",
    RAID = "Raid", RAID_LEADER = "Raid leader", RAID_WARNING = "Raid warning", INSTANCE = "Instance",
    INSTANCE_LEADER = "Instance leader", GUILD = "Guild", OFFICER = "Officer", WHISPER = "Whisper", CHANNEL = "Public channels" }
local flags = {}
for i, ch in ipairs(Words.CHANNELS) do flags[i] = { "words.channel." .. ch, CHANNEL_TEXT[ch] } end

V3.Options.AddGroup("chat", { name = "Word filter", order = 30, options = {
    { type = "switch", set = "words.enabled", name = "Word filter", text = "Checks the chat for your words. Nothing of yours, nothing of remembered players.", words = "censor" },
    { type = "select", set = "words.mode", name = "On a hit", text = "", dep = "words.enabled", choices = { { "censor", "Censor (***)" }, { "hide", "Hide the message" } } },
    { type = "list", set = "words.list", name = "Filtered words", text = "Words or whole phrases.", hint = "Word or phrase...", dep = "words.enabled" },
    { type = "flags", name = "Channels", text = "Only here the filter works.", flags = flags, dep = "words.enabled" },
    { type = "list", set = "words.whitelist", name = "Exceptions", text = "Nothing of these players is filtered. \"Name\" for every realm.", hint = "Name", dep = "words.enabled", words = "whitelist" },
    { type = "switch", set = "words.whole", name = "Whole words only", text = "\"boost\" then does not match \"booster\".", dep = "words.enabled", exp = true },
    { type = "switch", set = "words.case", name = "Match case", text = "", dep = "words.enabled", exp = true },
    { type = "button", name = "Reset the counters", text = "Censored and hidden, in the statistics.", label = "Reset", run = function() Words.ResetCounters() end, exp = true, words = "statistics" },
} })

V3.Options.AddGroup("chat", { name = "Message history", order = 40, options = {
    { type = "switch", set = "messages.enabled", name = "Keep messages of muted players", text = "What NBK hides, to read later in the main window.", dep = "mute.hide" },
    { type = "select", set = "messages.days", name = "Keep for", text = "", dep = "messages.enabled",
        choices = { { 7, "7 days" }, { 14, "14 days" }, { 30, "30 days" }, { 90, "90 days" }, { 0, "For good" } } },
    { type = "button", name = "See the messages", text = "In the main window.", label = "Open", run = function() Main:Open("messages") end },
    { type = "button", name = "Delete all messages", text = "Asks first.", label = "Delete...", danger = true, run = clear },
} })

local function byChannel()
    local count, items = {}, {}
    for _, p in pairs(Messages.All()) do
        for _, m in ipairs(p.list) do
            local label = Messages.ChannelText(m)
            count[label] = (count[label] or 0) + 1
        end
    end
    for label, n in pairs(count) do
        items[#items + 1] = { label = label, value = n, match = function(p)
            for _, m in ipairs(p.list) do if Messages.ChannelText(m) == label then return true end end
            return false
        end }
    end
    table.sort(items, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.label < b.label
    end)
    for i = #items, V3.Stats.TOP + 1, -1 do items[i] = nil end
    return items
end

V3.Stats.AddSection({ key = "channels", order = 90, title = "Kept messages by channel", name = "Channel", kind = "bars", page = "messages",
    shown = on, events = { "MESSAGES_CHANGED" }, items = byChannel })
V3.Stats.AddSection({ key = "words", order = 100, title = "Word filter", kind = "bars", events = { "WORDS_COUNTED" },
    items = function()
        local L, c = V3.L, Words.Counters()
        return { { label = L["Censored"], value = c.censored }, { label = L["Hidden"], value = c.hidden } }
    end })
