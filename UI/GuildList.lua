local _, V3 = ...
local ui, Main, Names, Reasons, Search, Guilds = V3.UI, V3.Main, V3.Names, V3.Reasons, V3.Search, V3.Guilds

local PANE, PAD = 300, 14
local OWN = "*"
local view

local function filled(s) if type(s) == "string" and s ~= "" then return s end end
local function reasonText(e) return Reasons.Text(filled(e.reason)) or "-" end

local function reasons(current)
    local L = V3.L
    local t, known = { { "", L["No reason"] } }, { [""] = true }
    local function add(r) if not known[r] then known[r] = true; t[#t + 1] = { r, Reasons.Text(r) } end end
    for _, r in ipairs(Reasons.Presets()) do add(r) end
    if current and Reasons.IsBuiltin(current) then add(current) end
    t[#t + 1] = { OWN, L["Custom reason..."] }
    return t, known
end

local function remove(keys)
    local L, gone = V3.L, Guilds.Remove(keys)
    if #gone == 0 then return end
    if view and view.picked then for _, g in ipairs(gone) do if g.key == view.picked then view.picked = nil end end end
    Main:Say(#gone == 1 and L["Removed: %s"]:format(Guilds.Text(gone[1].entry)) or L["%d guilds removed"]:format(#gone), function()
        for _, g in ipairs(gone) do Guilds.Put(g.entry) end
    end)
end

local function share(keys, on)
    for _, key in ipairs(keys) do Guilds.Update(key, { shareable = on }) end
end

function V3.GuildTools(anchor)
    local L, empty = V3.L, Guilds.Count() == 0
    local items = {
        { text = L["Export..."], onClick = function() V3.ExchangeWindow:Open("export", nil, "guilds") end, disabled = empty },
        { text = L["Import..."], onClick = function() V3.ExchangeWindow:Open("import") end },
    }
    if V3.Sync then items[#items + 1] = { text = L["Share..."], onClick = function() V3.Sync.Window("guilds") end, disabled = empty } end
    ui:Menu(anchor, items, 200)
end

function V3.OpenGuild(x)
    local key = type(x) == "table" and (Guilds.Key(x.name, x.realm)) or x
    Main:Open("blacklist", { view = "guilds", pick = key })
end

function V3.AddGuild(o)
    Main:Open("blacklist", { view = "guilds", add = o or {} })
end

function V3.AddGuildOf(name, realm)
    local L = V3.L
    local entry, key = Guilds.Add({ name = name, realm = realm })
    if not entry then
        if key == "already listed" then V3.OpenGuild(Guilds.Key(name, realm)) end
        return
    end
    V3.OpenGuild(key)
    Main:Say(L["Added: %s"]:format(Guilds.Text(entry)), function() Guilds.Remove({ key }) end)
end

local function makePane(v)
    local L = V3.L
    local p = CreateFrame("Frame", nil, v)
    local edge = ui:Line(p, nil, nil, 1, true); edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT")
    p.none = ui:Text(p, L["Pick a guild on the left, or add one."], 13, "muted", "CENTER")
    p.none:SetPoint("LEFT", 20, 0); p.none:SetPoint("RIGHT", -6, 0)
    p.title = ui:Text(p, "", 15, "text"); p.title:SetWordWrap(true)
    p.info = ui:Text(p, "", 12, "muted"); p.info:SetWordWrap(true)
    p.nameL, p.realmL = ui:Text(p, L["Guild name"], 12, "muted"), ui:Text(p, L["Realm"], 12, "muted")
    p.name = ui:Input(p, { hint = L["Guild name"], max = 60, onEnter = function() p.save:Click() end })
    p.realm = ui:Input(p, { hint = L["Realm"], max = 60, onEnter = function() p.save:Click() end })
    p.reasonL = ui:Text(p, L["Reason"], 12, "muted")
    p.reason = ui:Dropdown(p, { options = function() return (reasons(p.entry and p.entry.reason)) end, onSelect = function(key)
        p.custom = key == OWN
        if p.entry and key ~= OWN then Guilds.Update(p.key, { reason = key }) end
        if not p.entry then p.formReason = key ~= OWN and key or "" end
        Main:Draw()
        if key == OWN then p.own.edit:SetFocus() end
    end })
    local function saveOwn()
        if p.entry and p.custom then Guilds.Update(p.key, { reason = p.own:Get() }) end
    end
    p.own = ui:Input(p, { hint = L["Custom reason..."], max = 100, onEnter = saveOwn })
    p.own.edit:HookScript("OnEditFocusLost", saveOwn)
    p.notesL = ui:Text(p, L["Notes"], 12, "muted")
    local function saveNotes() if p.entry then Guilds.Update(p.key, { notes = p.notes:Get() }) end end
    p.notes = ui:Input(p, { multi = true, max = 1000, height = 64 })
    p.notes.edit:HookScript("OnEditFocusLost", saveNotes)
    p.cover = ui:Link(p, { text = L["Hidden (streamer mode) - show"], onClick = function() p.revealed = p.key; Main:Draw() end })
    p.shareRow = CreateFrame("Frame", nil, p); p.shareRow:SetHeight(24)
    p.shareText = ui:Text(p.shareRow, L["May be shared"], 13, "text"); p.shareText:SetPoint("LEFT")
    p.share = ui:Switch(p.shareRow, { onToggle = function(on) if p.entry then Guilds.Update(p.key, { shareable = on }) end end })
    p.share:SetPoint("RIGHT")
    p.remove = ui:Button(p, { text = L["Remove"], height = 24, onClick = function() if p.key then remove({ p.key }) end end })
    p.save = ui:Button(p, { text = L["Add guild"], style = "pri", height = 24, onClick = function()
        local reason = p.custom and p.own:Get() or p.formReason
        local entry, key = Guilds.Add({ name = p.name:Get(), realm = p.realm:Get(), reason = reason, notes = p.notes:Get() })
        if not entry then p.error = L[key]; Main:Draw(); return end
        p.form, p.error = nil, nil
        v.picked = key
        Main:Say(L["Added: %s"]:format(Guilds.Text(entry)), function() Guilds.Remove({ key }) end)
    end })
    p.cancel = ui:Button(p, { text = L["Cancel"], height = 24, onClick = function() p.form, p.error = nil, nil; Main:Draw() end })
    p.err = ui:Text(p, "", 12, "danger"); p.err:SetWordWrap(true)
    p.parts = { p.title, p.info, p.nameL, p.realmL, p.name, p.realm, p.reasonL, p.reason, p.own, p.notesL, p.notes, p.cover,
        p.shareRow, p.remove, p.save, p.cancel, p.err }
    p.view = v
    return p
end

local function put(r, y, w, h, gap)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", PAD, -y); r:SetWidth(w); r:Show()
    return y + (h or r:GetHeight()) + (gap or 6)
end
local function text(fs, s, y, w, gap)
    fs:SetText(s); fs:SetWidth(w)
    return put(fs, y, w, math.ceil(ui:TextHeight(fs)), gap)
end

local function info(e)
    local L, t = V3.L, {}
    t[1] = L["Added on %s."]:format(V3.FormatDate(e.addedAt))
    t[2] = e.lastSeen and L["Seen again: %d, last on %s."]:format(e.encounterCount or 0, V3.FormatDate(e.lastSeen)) or L["Not seen since."]
    return table.concat(t, " ")
end

local function drawPane(p, width)
    local L, v = V3.L, p.view
    for _, x in ipairs(p.parts) do x:Hide() end
    local w = width - 2 * PAD
    p.key = not p.form and v.picked or nil
    p.entry = p.key and Guilds.Find(p.key) or nil
    p.none:SetShown(not p.form and not p.entry)
    p.none:SetWidth(width - 26)
    if not p.form and not p.entry then return end
    local y = 6
    if p.form then
        y = text(p.title, L["New guild"], y, w, 10)
        y = put(p.nameL, y, w, 14, 3); y = put(p.name, y, w, nil, 8)
        if V3.flavor ~= "forever" then y = put(p.realmL, y, w, 14, 3); y = put(p.realm, y, w, nil, 8) end
        p.reason:Set(p.custom and OWN or p.formReason or "")
    else
        local e = p.entry
        y = text(p.title, Guilds.Text(e), y, w, 4)
        y = text(p.info, info(e), y, w, 10)
        if p.custom == nil or p.lastKey ~= p.key then
            local _, known = reasons(e.reason)
            p.custom = not known[e.reason or ""]
            p.own:Set(p.custom and Reasons.Text(e.reason) or "")
            p.notes:Set(e.notes or "")
            p.lastKey = p.key
        end
        p.reason:Set(p.custom and OWN or e.reason or "")
    end
    y = put(p.reasonL, y, w, 14, 3); y = put(p.reason, y, w, nil, 6)
    if p.custom then y = put(p.own, y, w, nil, 8) end
    y = put(p.notesL, y, w, 14, 3)
    local hidden = not p.form and Names.Streaming() and p.revealed ~= p.key and filled(p.entry.notes)
    if hidden then y = put(p.cover, y, w, nil, 8) else y = put(p.notes, y, w, nil, 8) end
    if p.form then
        if p.error then y = text(p.err, p.error, y, w, 6) end
        local half = (w - 8) / 2
        put(p.save, y, half); p.cancel:ClearAllPoints(); p.cancel:SetPoint("TOPLEFT", PAD + half + 8, -y); p.cancel:SetWidth(half); p.cancel:Show()
        return
    end
    if V3.Sync then y = put(p.shareRow, y, w, 24, 8); p.share:Set(p.entry.shareable ~= false) end
    put(p.remove, y + 4, w)
end

local function spec(chips)
    return {
        key = "guilds", title = "Blacklist",
        views = chips,
        list = Guilds.All,
        sort = { "added", true },
        columns = {
            { key = "name", text = "Guild", width = 220, sort = function(e) return Search.Fold(e.name) end, cell = function(e) return Guilds.Text(e) end },
            { key = "reason", text = "Reason", sort = function(e) return Search.Fold(reasonText(e)) end, cell = reasonText,
                note = function(e) return filled(e.notes) end },
            { key = "seen", text = "Last seen", width = 128, drop = 1, desc = true, sort = function(e) return e.lastSeen or 0 end,
                cell = function(e) return V3.FormatDate(e.lastSeen) end },
            { key = "added", text = "Added", width = 104, drop = 2, desc = true, sort = function(e) return e.addedAt or 0 end,
                cell = function(e) return V3.FormatDate(e.addedAt) end },
        },
        rows = {
            { image = function() return "close" end, tip = function() return V3.L["Remove"] end, onClick = function(key) remove({ key }) end },
        },
        bulk = function()
            local L, t = V3.L, {}
            if V3.Sync then
                t[#t + 1] = { L["Shareable"], function(keys) share(keys, true) end }
                t[#t + 1] = { L["Private"], function(keys) share(keys, false) end }
                t[#t + 1] = { L["Share..."], function(keys) V3.Sync.Window("guilds", keys) end }
            end
            t[#t + 1] = { L["Export"], function(keys) V3.ExchangeWindow:Open("export", keys, "guilds") end }
            t[#t + 1] = { L["Remove"], remove, true }
            return t
        end,
        menu = function(key)
            local L = V3.L
            ui:Menu(nil, { { text = L["Remove"], danger = true, onClick = function() remove({ key }) end } })
        end,
        buttons = { { text = function() return V3.L["Tools"] end, onClick = function(b) V3.GuildTools(b) end },
            { text = function() return V3.L["Add guild"] end, onClick = function() V3.AddGuild({}) end } },
        side = { width = PANE, make = makePane, draw = drawPane, shown = function(v) return v.side ~= nil and v.side.form == true end },
        hint = "Players of these guilds: a line in the tooltip, a warning in the group, invites declined, red in /who.",
        empty = { "nav-blacklist", "No guilds yet", "Put a whole guild on your blacklist: right-click one of its players, or add it here.", "Add guild",
            function() V3.AddGuild({}) end },
    }
end

local function fromPlayer(key)
    local name, realm = Guilds.OfPlayer(key)
    if not name then return nil end
    local L = V3.L
    local g, gkey = Guilds.Get(name, realm)
    if g then return L["Guild <%s>: on your blacklist"]:format(Guilds.Text(g)), function() V3.OpenGuild(gkey) end end
    return L["Put guild <%s> on the blacklist"]:format(Guilds.Text({ name = name, realm = realm })), function() V3.AddGuildOf(name, realm) end
end

V3.Menus.Add(12, function(root, p)
    local label, fn = fromPlayer(p.key)
    if label then root:CreateButton(label, fn) end
end)
V3.Actions.AddMenu(12, function(add, key)
    local label, fn = fromPlayer(key)
    if label then add(label, fn) end
end)

local function guildArg(args)
    local text, rest = Names.SplitArg(args)
    if not text then return nil end
    local name, realm = text:match("^(.-)%-(.+)$")
    return name or text, realm, rest
end
V3.WhenAwake(function()
    V3.AddCommand("guild", function(args)
        local L = V3.L
        local verb, rest = (args or ""):match("^(%S*)%s*(.-)$")
        verb = verb:lower()
        local name, realm, reason = guildArg(rest)
        if not name or (verb ~= "add" and verb ~= "remove") then return false end
        if verb == "add" then
            local entry, err = Guilds.Add({ name = name, realm = realm, reason = reason })
            V3.Print(entry and L["Added: %s"]:format(Guilds.Text(entry)) or L["could not add:"] .. " " .. L[err])
        else
            local _, key = Guilds.Get(name, realm)
            local gone = key and Guilds.Remove({ key }) or {}
            V3.Print(#gone > 0 and L["Removed: %s"]:format(Guilds.Text(gone[1].entry)) or L["could not remove:"] .. " " .. L["not found"])
        end
    end)
end)

function V3.GuildList(parent, chips)
    view = V3.ListPage(parent, spec(chips))
    local open = view.Open

    function view:Open(o)
        open(self, o)
        local pane = self.side
        if o and o.pick then self.picked, Main.reveal = o.pick, o.pick end
        if pane and o and o.add then
            pane.form, pane.error, pane.custom, pane.formReason = true, nil, nil, ""
            pane.name:Set(o.add.name or ""); pane.realm:Set(o.add.realm or Names.OwnRealm()); pane.notes:Set(""); pane.own:Set("")
        elseif pane then
            pane.form, pane.custom = nil, nil
        end
    end
    V3.On("GUILDS_CHANGED", function() view.dirty = true; Main:Later() end)
    return view
end
