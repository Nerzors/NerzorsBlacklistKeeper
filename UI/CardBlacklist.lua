local _, V3 = ...
local ui, Main, Card, Actions, Names, Classes, Reasons, Blacklist, Ignore, Group =
    V3.UI, V3.Main, V3.Card, V3.Actions, V3.Names, V3.Classes, V3.Reasons, V3.Blacklist, V3.Ignore, V3.Group

local OWN = "*"
local ROLES = { { "TANK", "Tank" }, { "HEALER", "Healer" }, { "DAMAGER", "DPS" } }

local function reasons()
    local L = V3.L
    local t, known = { { "", L["No reason"] } }, { [""] = true }
    local function add(r)
        if not known[r] then known[r] = true; t[#t + 1] = { r, Reasons.Text(r) } end
    end
    for _, r in ipairs(Reasons.Presets()) do add(r) end

    local now = Card:Get("reason")
    if Reasons.IsBuiltin(now) then add(now) end
    t[#t + 1] = { OWN, L["Custom reason..."] }
    return t, known
end

local function classes()
    local t, known = { { "", V3.L["Unknown"] } }, {}
    local function add(class)
        if class ~= "" and not known[class] then known[class] = true; t[#t + 1] = { class, V3.Search.ClassName(class) } end
    end
    for _, class in ipairs(CLASS_SORT_ORDER or {}) do add(class) end
    add(Card:Get("class"))
    for _, x in ipairs(t) do if x[2] == "" then x[2] = x[1] end end
    return t
end

local function roles()
    local t = { { "", V3.L["None"] } }
    for i, r in ipairs(ROLES) do t[i + 1] = { r[1], V3.L[r[2]] } end
    return t
end

local function makeFields(c)
    local L, p = V3.L, {}
    p.reasonL = Card.Label(c, L["Reason"])
    p.reason = ui:Dropdown(c, { options = function() return (reasons()) end, onSelect = function(key)
        p.own.edit:ClearFocus()
        Card.own = key == OWN and "new" or nil
        if key ~= OWN then return Card:Set("reason", key) end
        if Card.form then Card:Set("reason", "") end
        Card:Draw()
        p.own.edit:SetFocus()
    end })
    p.own = Card.Input(c, { field = "reason", hint = L["Custom reason..."], max = 100 })
    p.noteL = Card.Label(c, L["Notes"])
    p.note = Card.Notes(c, { field = "notes", multi = true, max = 1000, height = 64 })
    p.classL, p.roleL = Card.Label(c, L["Class"]), Card.Label(c, L["Role"])
    p.class = ui:Dropdown(c, { options = classes, onSelect = function(key) Card:Set("class", key) end })
    p.role = ui:Dropdown(c, { options = roles, onSelect = function(key) Card:Set("role", key) end })
    p.mute = Card.Switch(c, L["Mute chat"], function(on) Card:Set("mute", on) end)
    p.pinned = Card.Switch(c, L["Pin"], function(on) Card:Set("pinned", on) end)
    p.shareable = Card.Switch(c, L["May be shared"], function(on) Card:Set("shareable", on) end)
    return p
end

local function drawFields(p, at, has)
    local reason = Card:Get("reason")
    local _, known = reasons()
    local own = Card.own or not known[reason]
    at:Put(p.reasonL, 3, 14)
    at:Put(p.reason, 6); p.reason:Set(own and OWN or reason)
    if own then at:Put(p.own, 6); p.own:Fill(Card.own == "new" and known[reason] and "" or Reasons.Text(reason)) end
    at:Put(p.noteL, 3, 14)
    p.note:PutAt(at, Card:Get("notes"))
    local class, role = has("class"), has("role")
    if class and role then
        at:Half(p.classL, p.roleL, 3, 14)
        at:Half(p.class, p.role, 8)
    elseif class then
        at:Put(p.classL, 3, 14); at:Put(p.class, 8)
    elseif role then
        at:Put(p.roleL, 3, 14); at:Put(p.role, 8)
    end
    if class then p.class:Set(Card:Get("class")) end
    if role then p.role:Set(Card:Get("role")) end
    for _, field in ipairs({ "mute", "pinned", "shareable" }) do
        if has(field) then at:Put(p[field], 3); p[field].switch:Set(Card:Get(field)) end
    end
end

local function all(field) return field ~= "shareable" or V3.Sync ~= nil end

local function info(e)
    local L, t = V3.L, {}
    if e.addedAt then
        t[1] = e.zone and e.zone ~= "" and L["Added on %s in %s."]:format(V3.FormatDate(e.addedAt), e.zone) or L["Added on %s."]:format(V3.FormatDate(e.addedAt))
    end
    if e.source then t[#t + 1] = L["By the addon %s."]:format(e.source) end
    if e.lastSeen then t[#t + 1] = L["Seen again: %d, last on %s."]:format(e.encounterCount or 0, V3.FormatDate(e.lastSeen)) else t[#t + 1] = L["Not seen since."] end
    local former = Names.FormerShown(e.formerNames)
    if former ~= "" then t[#t + 1] = L["Formerly: %s."]:format(former) end
    return table.concat(t, " ")
end

Card.AddSection({
    key = "blacklist", order = 10, title = "Blacklist", pages = { "blacklist" },
    listed = function(who) return Blacklist.Find(who.key) ~= nil end,
    summary = function(who)
        local e = Blacklist.Find(who.key)
        if not e then return nil end
        return e.reason and e.reason ~= "" and Reasons.Text(e.reason) or V3.L["No reason"]
    end,
    badge = function(who) if Blacklist.Find(who.key) then return V3.L["Blacklist"], "danger" end end,
    link = function(who) if Blacklist.Find(who.key) then return V3.L["Remove"], function() Actions.Remove({ who.key }) end end end,
    make = function(c)
        local p = { fields = makeFields(c) }
        p.info = ui:Text(c, "", 12, "muted"); p.info:SetWordWrap(true)
        p.add = ui:Button(c, { text = V3.L["Add to blacklist"], onClick = function() V3.AddPlayer(Card.who) end })
        return p
    end,
    draw = function(p, at, who)
        local entry = Blacklist.Find(who.key)
        if not entry then return at:Row({ p.add }) end
        drawFields(p.fields, at, all)
        at.y = at.y + 3
        at:Text(p.info, info(entry), 4)
    end,
})

local wanted = {}
V3.On("IGNORE_UPDATED", function() wanted = {} end)

Card.AddSection({
    key = "ignore", order = 30, title = "Ignore list", pages = { "ignore" },
    shown = function() return Ignore.Available() end,
    listed = function(who) return Ignore.Find(who.key) ~= nil end,
    summary = function(who) return Ignore.Find(who.key) and V3.L["Ignored"] or nil end,
    badge = function(who) if Ignore.Find(who.key) then return V3.L["Ignored"], "muted" end end,
    make = function(c)
        local p = { here = Card.Switch(c, V3.L["This character"], function(on)
            local who = Card.who
            if Actions.Ignore(who.key, on, who) then
                wanted[who.key] = on
                C_Timer.After(3, function() wanted[who.key] = nil; Main:Later() end)
            end
            Card:Draw()
        end) }
        p.more = ui:Link(c, { text = "", onClick = function() if p.go then p.go() end end })
        return p
    end,
    draw = function(p, at, who)
        local on = wanted[who.key]
        if on == nil then on = Ignore.Find(who.key) ~= nil end
        at:Put(p.here, 4)
        p.here.switch:Set(on)

        local text, go
        if V3.IgnoreCardLine then text, go = V3.IgnoreCardLine(who) end
        if text then
            p.go = go
            p.more:Label(text)
            at:Put(p.more, 4, p.more:Fit(at.width))
        end
    end,
})

local MAX = 6
local SETTING = { class = "add.class", role = "add.role", mute = "add.mute", pinned = "add.pin", shareable = "add.share" }
local function has(field) return all(field) and V3.Settings.Get(SETTING[field]) end

local kinds = {}
function Card.AddKind(k) kinds[#kinds + 1] = k end
local function kindsShown()
    local t = {}
    for _, k in ipairs(kinds) do if not k.shown or k.shown() then t[#t + 1] = k end end
    return t
end

local function kindOf(f)
    for _, k in ipairs(kindsShown()) do if k.key == f.to then return k end end
end

function Card.Suggestions(listed)
    local t, seen, own = {}, {}, Names.UnitKey("player")
    local raid = V3.Settings.Get("add.raid")
    listed = listed or Blacklist.Find
    local function add(key, name, realm, class)
        if #t >= MAX or not key or key == own or seen[key] or listed(key) then return end
        seen[key] = true
        t[#t + 1] = { key = key, name = name, realm = realm, class = class }
    end
    local key, name, realm = Names.UnitKey("target")
    add(key, name, realm, Classes.OfUnit("target"))
    if raid or not Group.IsRaid() then
        for _, m in ipairs(Group.Members()) do add(m.key, m.name, m.realm, m.class) end
    end
    for _, m in ipairs(Group.Former()) do
        if raid or not m.wasRaid then add(m.key, m.name, m.realm, m.class) end
    end
    return t
end

local function known(f)
    return f.player and f.player.key == Names.Key(f.name) and f.player or nil
end
local function classOf(f)
    if f.class and f.class ~= "" then return f.class end
    local k = known(f)
    if k and k.class then return k.class end
    local key = Names.Key(f.name)
    return key and Classes.Find(key) or nil
end

local function makeForm(c)
    local L, p = V3.L, {}
    p.nameL = Card.Label(c, V3.flavor == "forever" and L["Name"] or L["Name"] .. " (Name-Realm)")
    p.name = Card.Input(c, { field = "name", hint = L["Name"] })
    p.error = ui:Text(c, "", 13, "danger"); p.error:SetWordWrap(true)
    p.other = ui:Link(c, { text = L["Open entry"], key = "accent", onClick = function() Card.form.touched = nil; Card:Open(Card.form.other) end })
    p.offerL = Card.Label(c, L["Target and group:"])
    p.offer = {}
    for i = 1, MAX do
        p.offer[i] = ui:Button(c, { text = "", style = "chip", onClick = function(b)
            local f = Card.form
            f.player, f.class = b.player, nil
            p.name.edit:ClearFocus()
            Card:Set("name", b.player.name .. Names.RealmSuffix(b.player.realm))
        end })
    end
    p.fields = makeFields(c)
    ui:TabOrder({ p.name, p.fields.own, p.fields.note })
    local function to(key) return function() Card.form.to = key; Card:Draw() end end
    p.toBlacklist = ui:Button(c, { text = L["Blacklist"], style = "chip", height = 24, onClick = to(nil) })
    p.kinds = {}
    for _, k in ipairs(kinds) do
        p.kinds[k.key] = { chip = ui:Button(c, { text = L[k.text], style = "chip", height = 24, onClick = to(k.key) }), parts = k.make(c) }
    end
    return p
end

local function drawForm(p, at, f)
    local kind = kindOf(f)
    at:Put(p.nameL, 3, 14)
    at:Put(p.name, 6); p.name:Fill(f.name)
    if f.error then
        at:Text(p.error, f.error, 4)
        if f.other then at:Row({ p.other }, 6) end
    end
    local list, row = Card.Suggestions(kind and kind.listed), {}
    for i, s in ipairs(list) do
        local b = p.offer[i]
        b.player = s
        b:Label(Names.Display(s.name, nil, V3.Settings.Get("list.classColor") and Classes.Hex(s.class) or nil))
        b.tip = not Names.Streaming() and Names.RealmSuffix(s.realm) ~= "" and s.name .. Names.RealmSuffix(s.realm) or nil
        b:Select(Names.Key(f.name) == s.key)
        row[i] = b
    end
    if #row > 0 then
        at:Put(p.offerL, 4, 14)
        at:Row(row, 8)
    end
    local shown = kindsShown()
    if #shown > 0 then
        local chips = { p.toBlacklist }
        p.toBlacklist:Select(kind == nil)
        for _, k in ipairs(shown) do
            local chip = p.kinds[k.key].chip
            chip:Select(k == kind)
            chips[#chips + 1] = chip
        end
        at:Row(chips, 10)
    end
    if kind then return kind.draw(p.kinds[kind.key].parts, at, f) end
    drawFields(p.fields, at, has)
end

local function saveForm(f)
    local L = V3.L
    local key, name, realm = Names.Key(f.name)
    f.error, f.other = nil, nil
    local k, kind = known(f), kindOf(f)
    local entry, err, text, undo
    if not key then
        err = L["name required"]
    elseif kind then
        entry, err, f.other, text, undo = kind.save(f, { key = key, name = name, realm = realm, class = classOf(f), zone = k and k.zone })
    elseif Blacklist.Find(key) then
        err, f.other = L["%s is already on your blacklist."]:format(Actions.Name(Blacklist.Find(key))), key
    else
        entry, err = Blacklist.Add({ name = name, realm = realm, class = classOf(f), reason = f.reason, notes = f.notes, zone = k and k.zone,
            role = f.role ~= "" and f.role or nil, mute = f.mute, pinned = f.pinned, shareable = f.shareable, why = "list" })
        err = err and L[err]
    end
    if not entry then
        f.error = err
        Card:Draw()
        return false
    end
    f.touched = nil
    Main.query, Main.reveal = "", key
    Main.frame.search:Set("")
    Card:Open(key, entry)
    Main:Say(text or L["added %s"]:format(Actions.Name(entry)), undo or function() Blacklist.RemoveKey(key, { why = "undo" }) end)
    return true
end

Card.SetForm({
    title = "Add player", make = makeForm, draw = drawForm, save = saveForm,
    get = function(f, field)
        if field == "class" then return classOf(f) or "" end
        return f[field]
    end,
    focus = function(f)
        local p, kind = Card.frame.form, kindOf(f)
        local box = f.name == "" and p.name or kind and kind.focus(p.kinds[kind.key].parts) or p.fields.note
        box.edit:SetFocus()
    end,
})

local function show() if not (Main.frame and Main.frame:IsShown()) then Main:Open("blacklist") end end
function V3.AddPlayer(p)
    show()
    Card:New(p)
end
function V3.EditPlayer(key)
    show()
    Main.reveal = key
    Card:Open(key)
end
function V3.OpenPlayer(key)
    Main:Open("blacklist")
    V3.EditPlayer(key)
end

V3.WhenAwake(function()
    V3.OnGame("PLAYER_TARGET_CHANGED", function() if Card.form then Main:Later() end end)
end)
