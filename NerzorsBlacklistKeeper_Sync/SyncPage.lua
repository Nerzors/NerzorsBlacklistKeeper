local V3 = _G.NBK
if not V3 then return end
local ui, Names, Classes, Reasons, Blacklist, Exchange, Sync, S =
    V3.UI, V3.Names, V3.Classes, V3.Reasons, V3.Blacklist, V3.Exchange, V3.Sync, V3.Settings

local WIDTH, PAD, TOP = 480, 26, 56
local SLOW = 10

local WHY = {
    ["sync disabled"] = "Sharing is off in the settings.",
    ["missing target"] = "Enter a name.",
    ["not in a guild"] = "You are not in a guild.",
    ["not in a group"] = "You are not in a group.",
    ["list is empty"] = "Nothing to share.",
    ["only private entries"] = "All entries are private: nothing to share.",
    ["unknown list"] = "This list can't be shared.",
}

local function where(channel, target)
    local L = V3.L
    if channel == "WHISPER" then return target end
    return channel == "GUILD" and L["your guild"] or channel == "RAID" and L["your raid"] or L["your group"]
end

local whispered = false
function Sync.Say(channel, target, ok, sent, held, seconds)
    local L = V3.L
    if not ok then
        local text = L[WHY[sent] or "Sharing failed."]
        V3.Print(text)
        return text, false
    end
    local text = L["Shared %d entries with %s."]:format(sent, where(channel, target))
    if held > 0 then text = text .. " " .. L["%d private entries stay here."]:format(held) end

    if (seconds or 0) >= SLOW then text = text .. " " .. L["It arrives in about %d seconds."]:format(seconds) end
    if S.Get("sync.announce") then
        V3.Print(text)

        if channel == "WHISPER" and not whispered then
            whispered = true
            V3.Print(L["Tip: an addon whisper only arrives with friends, guild mates, group mates, or after a normal whisper."])
        end
    end
    return text, true
end

local W = {}
local f

local function share(channel, target)
    local text, good = Sync.Say(channel, target, Sync.Share(channel, target, W.list, W.keys))
    f.said:SetText(text)
    ui:Paint(f.said, "text", good and "accent" or "danger")
end

local function group() return IsInRaid() and "RAID" or "PARTY" end

local function build()
    local L = V3.L
    f = ui:Window({ name = "Share", title = L["Share"], width = WIDTH, height = 330, key = "share", draw = function() Sync.Draw() end })
    f:Place("CENTER", 0, 60)
    Sync.frame = f
    f.what = ui:Text(f, "", 13, "text"); f.what:SetPoint("TOPLEFT", PAD, -TOP); f.what:SetWordWrap(true)
    f.lists = {}
    for i, x in ipairs({ { "blacklist", "Blacklist" }, { "remember", "Remember" } }) do
        f.lists[i] = ui:Button(f, { text = L[x[2]], style = "chip", onClick = function() W.list = x[1]; f.said:SetText(""); Sync.Draw() end })
        f.lists[i].list = x[1]
    end
    f.guild = ui:Button(f, { text = L["To your guild"], onClick = function() share("GUILD") end, tip = L["You are not in a guild."] })
    f.group = ui:Button(f, { text = L["To your group"], onClick = function() share(group()) end, tip = L["You are not in a group."] })
    f.toLabel = ui:Text(f, L["To one player:"], 13, "text")
    f.name = ui:Input(f, { hint = L["Name"], onEnter = function(text) share("WHISPER", text:match("^%s*(.-)%s*$")) end })
    f.name:SetWidth(220)
    f.whisper = ui:Button(f, { text = L["Whisper"], onClick = function() share("WHISPER", f.name:Get():match("^%s*(.-)%s*$")) end })
    f.hint = ui:Text(f, L["Private entries stay here. The game delivers whispers of addons only to friends, guild and group mates, or after a normal whisper."], 12, "muted")
    f.hint:SetWordWrap(true)
    f.said = ui:Text(f, "", 13, "accent"); f.said:SetWordWrap(true)
end

function Sync.Window(list, keys)
    if not f then build() end
    W.list, W.keys = list or "blacklist", keys
    f.said:SetText("")
    f.name:Set("")
    if f:IsShown() then Sync.Draw() else f:Show() end
end

function Sync.Draw()
    if not f or not f:IsShown() then return end
    local L, w = V3.L, WIDTH - 2 * PAD
    local wire = Sync.WIRE[W.list] or W.list
    local y = TOP

    local lists = not W.keys and Exchange.Get("rememberme") ~= nil
    for _, b in ipairs(f.lists) do
        b:SetShown(lists)
        if lists then b:Select(b.list == W.list) end
    end
    if lists then
        f.lists[1]:ClearAllPoints(); f.lists[1]:SetPoint("TOPLEFT", PAD, -y)
        f.lists[2]:ClearAllPoints(); f.lists[2]:SetPoint("LEFT", f.lists[1], "RIGHT", 6, 0)
        y = y + 30
    end
    local only
    if W.keys then only = {}; for _, key in ipairs(W.keys) do only[key] = true end end
    local lines, held = {}, 0
    if Exchange.Get(wire) then lines, held = Exchange.Lines({ list = wire, keys = only, sharedOnly = true }) end
    local text = (W.keys and L["Selection: %d entries"] or W.list == "remember" and L["Remember: %d entries"] or L["Blacklist: %d entries"]):format(#lines)
    if held > 0 then text = text .. " · " .. L["%d private stay here"]:format(held) end
    f.what:SetText(text); f.what:SetWidth(w)
    f.what:ClearAllPoints(); f.what:SetPoint("TOPLEFT", PAD, -y)
    y = y + math.ceil(ui:TextHeight(f.what)) + 14
    local some = #lines > 0
    f.guild:ClearAllPoints(); f.guild:SetPoint("TOPLEFT", PAD, -y)
    f.group:ClearAllPoints(); f.group:SetPoint("LEFT", f.guild, "RIGHT", 8, 0)
    f.guild:Usable(some and IsInGuild()); f.group:Usable(some and IsInGroup())
    f.guild.tip = not IsInGuild() and L["You are not in a guild."] or nil
    f.group.tip = not IsInGroup() and L["You are not in a group."] or nil
    y = y + 28 + 16
    f.toLabel:ClearAllPoints(); f.toLabel:SetPoint("TOPLEFT", PAD, -y)
    y = y + 20
    f.name:ClearAllPoints(); f.name:SetPoint("TOPLEFT", PAD, -y)
    f.whisper:ClearAllPoints(); f.whisper:SetPoint("LEFT", f.name, "RIGHT", 8, 0)
    f.whisper:Usable(some)
    y = y + 28 + 16
    f.hint:SetWidth(w); f.hint:ClearAllPoints(); f.hint:SetPoint("TOPLEFT", PAD, -y)
    y = y + math.ceil(ui:TextHeight(f.hint)) + 12
    f.said:SetWidth(w); f.said:ClearAllPoints(); f.said:SetPoint("TOPLEFT", PAD, -y)
    y = y + math.max(18, math.ceil(ui:TextHeight(f.said))) + 20
    f:SetHeight(y)
end

local function label(list)
    local spec = Exchange.Get(list)
    return spec and V3.L[spec.label] or list
end

local function show(p)
    local parsed = Exchange.Parse(p.text)
    local text = parsed and #parsed.entries > 0 and Exchange.Code(parsed) or p.text:gsub("|", "||")
    V3.ExchangeWindow:Open("import", nil, nil, { text = text, sender = p.sender })
end

V3.On("SYNC_COMING", function(sender, list, count, seconds)
    if seconds < SLOW then return end
    V3.Print(V3.L["%s is sending you %d entries (%s). That takes about %d seconds."]:format(sender, count, label(list), seconds))
end)

V3.On("SYNC_RECEIVED", function(sender, list, text, count)
    local L = V3.L
    V3.Print(L["%s shared %d entries (%s)."]:format(sender, count, label(list)))
    if S.Get("sync.preview") then return show({ text = text, sender = sender }) end
    V3.Print(L["/nbk share show opens it."])
end)

V3.On("SYNC_PAUSED", function()
    V3.Print(V3.L["Sharing paused: the game locks the chat right now. It goes on by itself afterwards."])
end)

V3.On("SYNC_OFFLINE", function(target)
    V3.Print(V3.L["%s is not online: sharing stopped."]:format(target or "?"))
end)

local waiting, showing = {}, nil

local function apply(x)
    if x.list ~= "blacklist" then return Exchange.Get(x.list).apply(x.entry, "merge") end
    if Blacklist.Find(x.key) then return end
    local e = {}
    for k, v in pairs(x.entry) do e[k] = v end
    e.addedAt, e.reason, e.notes, e.zone = e.addedAt or time(), e.reason or "", e.notes or "", e.zone or ""
    Blacklist.Put(e, { why = "sync" })
end

local ask
local function done(x, take)
    if showing ~= x then return end
    showing = nil
    if take then apply(x) end
    table.remove(waiting, 1)
    ask()
end

ask = function()
    local x = waiting[1]
    if not x then return end
    local L, e = V3.L, x.entry
    local lines = { L["%s shares a player with you:"]:format(x.sender), "", Names.Display(e.name, e.realm, Classes.Hex(e.class)) }
    local reason = e.reason and e.reason ~= "" and Reasons.Text(e.reason) or L["no reason logged"]
    lines[#lines + 1] = L["Reason"] .. ": " .. reason
    if e.notes and e.notes ~= "" then lines[#lines + 1] = L["Notes"] .. ": " .. e.notes end
    local many = #waiting > 1
    showing = false
    ui:Confirm({
        id = "syncPush", title = L["Shared with you"], text = table.concat(lines, "\n"), enter = false,
        yes = x.list == "blacklist" and L["Add to blacklist"] or L["Take over"], no = L["Decline"],
        extra = many and L["Take all (%d)"]:format(#waiting) or nil,
        onYes = function() done(x, true) end,
        onNo = function() done(x, false) end,
        onExtra = many and function()
            if showing ~= x then return end
            showing = nil
            local all = waiting
            waiting = {}
            V3.Batch(function() for _, y in ipairs(all) do apply(y) end end)
        end or nil,
    })
    showing = x
end

V3.On("SYNC_PUSHED", function(sender, list, entry, key)
    V3.Print(V3.L["%s auto-shared %s."]:format(sender, Names.Display(entry.name, entry.realm)))
    for _, x in ipairs(waiting) do if x.key == key and x.list == list then return end end
    waiting[#waiting + 1] = { sender = sender, list = list, entry = entry, key = key }
    ask()
end)

V3.Menus.Add(15, function(root, p)
    if not S.Get("sync.enabled") or Blacklist.Count() == 0 or not Sync.Reachable(p) then return end
    local L = V3.L
    root:CreateButton(L["Send my blacklist to %s"]:format(p.name), function()
        local target = Sync.Target(p.name, p.realm)
        Sync.Say("WHISPER", target, Sync.Share("WHISPER", target, "blacklist"))
    end)
end)

V3.AddCommand("share", function(args)
    local L = V3.L
    local what = Names.SplitArg(args)
    if not what then V3.Print(L["usage:"] .. " /nbk share guild | party | raid | " .. L["Name"] .. " | show"); return end
    local lower = what:lower()
    if lower == "show" then
        local p = Sync.Pending()
        if not p then V3.Print(L["Nothing was shared with you."]) return end
        return show(p)
    end
    local channel, target = ({ guild = "GUILD", party = "PARTY", raid = "RAID" })[lower], nil
    if not channel then channel, target = "WHISPER", Sync.Target(what) end
    Sync.Say(channel, target, Sync.Share(channel, target, "blacklist"))
end)

local on = { dep = "sync.enabled" }
local function dep(id, x) x = x or {}; x.dep = id; return x end
V3.Options.AddGroup("sync", { name = "Sharing", options = {
    { type = "switch", set = "sync.enabled", name = "Share (send and receive)", text = "Off: nothing goes out, and nothing is taken in." },
    { type = "select", set = "sync.from", name = "Receive from", text = "Your guild counts as friends, too.", dep = on.dep,
        choices = { { "anyone", "anyone" }, { "guild", "your guild" }, { "friends", "friends and your guild" }, { "none", "nobody" } } },
    { type = "switch", set = "sync.preview", name = "Open the preview when a list arrives", text = "Nothing is taken over without your yes.", dep = on.dep },
    { type = "switch", set = "sync.announce", name = "Say in the chat when I share", text = "", dep = on.dep },
    { type = "switch", set = "sync.shareNew", name = "New entries may be shared", text = "Can be changed for every player." },
    dep("sync.enabled", { type = "switch", set = "sync.exportShared", name = "Export only shareable entries", text = "", exp = true }),
    dep("sync.enabled", { type = "switch", set = "sync.debug", name = "Log in the chat", text = "To find a fault.", exp = true, words = "debug" }),
} })
V3.Options.AddGroup("sync", { name = "Send now", options = {
    { type = "button", name = "Share your list", text = "With your guild, your group or one player.", label = "Share...", run = function() Sync.Window("blacklist") end, dep = on.dep },
} })
V3.Options.AddGroup("sync", { name = "Automatically", options = {
    { type = "switch", set = "sync.auto", name = "Share new blacklist entries automatically", text = "Each one right after you add it. Not private ones.", dep = on.dep },
    { type = "select", set = "sync.autoTo", name = "Send to", text = "", dep = "sync.auto",
        choices = { { "guild", "your guild" }, { "friends", "friends online" }, { "specific", "certain characters" } } },
    { type = "list", set = "sync.autoWho", name = "Characters", text = "For \"certain characters\".", dep = "sync.auto",
        hint = V3.flavor == "forever" and "First and second name" or "Name-Realm" },
} })
