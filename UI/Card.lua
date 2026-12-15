local _, V3 = ...
local ui, Main, Actions, Names, Classes, Reasons, Blacklist = V3.UI, V3.Main, V3.Actions, V3.Names, V3.Classes, V3.Reasons, V3.Blacklist

local Card = { draft = {} }
V3.Card = Card
Main.card = Card

local FOOT = 46

local function instant() return V3.Settings.Get("card.instant") end

local sections = {}
Card.sections = sections
local form
function Card.AddSection(s)
    sections[#sections + 1] = s
    table.sort(sections, function(a, b) return a.order < b.order end)
end
function Card.SetForm(f) form = f end
local stores, finders = {}, {}
function Card.AddStore(prefix, s) stores[prefix] = s end
function Card.AddFinder(fn) finders[#finders + 1] = fn end

function Card:IsOpen() return self.form ~= nil or Main.selected ~= nil end

local function player(key, known)
    local e = Blacklist.Find(key) or known
    for _, fn in ipairs(finders) do
        if e then break end
        e = fn(key)
    end
    return e and { key = key, name = e.name, realm = e.realm, class = e.class } or nil
end

local function blur()
    for _, box in ipairs(Card.inputs or {}) do box.edit:ClearFocus() end
end

local function load(key, who)
    Main.selected, Card.who, Card.form, Card.draft, Card.own, Card.revealed = key, who, nil, {}, nil, nil
    blur()
    if Card.frame then Card.frame.scroll:Top() end
end

function Card:Open(key, known)
    if key == Main.selected and not self.form then return Main:Draw() end
    local who = player(key, known)
    if not who then return end
    self:Leave(function() load(key, who); Main:Draw() end)
end
function Card:Close()
    self:Leave(function() load(nil); Main:Draw() end)
end

function Card:New(p)
    if self.form and not p.name then return form.focus(self.form) end
    self:Leave(function()
        local back = self.form and self.form.back or Main.selected and self.who
        load(nil)
        self.form = {
            back = back or nil, player = p.key and p or nil, to = p.to,
            name = p.name and p.name .. Names.RealmSuffix(p.realm) or "",
            reason = p.reason or "", notes = p.notes or "", role = "", pinned = false,
            mute = V3.Settings.Get("mute.new"), shareable = V3.Settings.Get("sync.shareNew"),
        }
        Main:Draw()
        form.focus(self.form)
    end)
end

function Card:Cancel()
    local back = self.form.back
    load(back and back.key, back and player(back.key, back))
    Main:Draw()
end

local function saved(entry, field)
    local v = entry[field]
    if field == "mute" or field == "shareable" then return v ~= false end
    if field == "pinned" then return v == true end
    return v or ""
end

local BLACKLIST = { find = Blacklist.Find, update = Blacklist.Update, saved = saved }

local function storeOf(field)
    local prefix, rest = field:match("^(%a+)%.(.+)$")
    if prefix and stores[prefix] then return stores[prefix], rest end
    return BLACKLIST, field
end

function Card:Dirty()
    if self.form then return self.form.touched == true end

    for field in pairs(self.draft) do
        if not storeOf(field).find(Main.selected) then self.draft[field] = nil end
    end
    return next(self.draft) ~= nil
end

function Card:Get(field)
    if self.form then return form.get(self.form, field) end
    local v = self.draft[field]
    if v ~= nil then return v end
    local s, name = storeOf(field)
    local entry = s.find(Main.selected)
    if not entry then return "" end
    return s.saved(entry, name)
end

function Card:Set(field, value, typing)
    if field == "reason" then
        value = Reasons.Key(value)
        if typing then self.own = true end
    end
    if self.form then
        self.form[field], self.form.touched, self.form.error = value, true, nil
    else
        local s, name = storeOf(field)
        local entry = s.find(Main.selected)
        if not entry then return end
        if value == s.saved(entry, name) then value = nil end
        self.draft[field] = value
        if instant() and not typing then return self:Save() end
    end
    self:Draw()
end

function Card:Save()
    if self.form then return form.save(self.form) end
    local key, fields, lists = Main.selected, self.draft, {}
    self.draft, self.own = {}, nil
    blur()
    for field, value in pairs(fields) do
        local s, name = storeOf(field)
        local entry = s.find(key)
        if entry then
            local l = lists[s] or { new = {}, old = {} }
            lists[s] = l
            l.new[name], l.old[name] = value, s.saved(entry, name)
        end
    end
    if next(lists) then
        local function put(which)
            V3.Batch(function()
                for s, l in pairs(lists) do if s.find(key) then s.update(key, l[which]) end end
            end)
        end
        put("new")
        Main:Say(V3.L["Saved: %s"]:format(Actions.Name(self.who)), function() put("old") end)
    end
    Main:Draw()
    return true
end
function Card:Discard()
    if self.form then return self:Cancel() end
    self.draft, self.own = {}, nil
    blur()
    Main:Draw()
end

function Card:Leave(fn)
    if not self.form and instant() and self:Dirty() then self:Save() end
    if not self:Dirty() then return fn() end
    local L = V3.L
    ui:Confirm({
        id = "unsaved", title = L["Not saved yet"],
        text = self.form and L["The new player is not saved yet."] or L["Your changes to %s are not saved yet."]:format(Actions.Name(self.who)),
        yes = L["Save"], onYes = function() if self:Save() then fn() end end,
        extra = L["Discard"], onExtra = function() fn() end,
        no = L["Back"],
    })
end

function Card.Input(parent, o)
    local box
    box = ui:Input(parent, { hint = o.hint, multi = o.multi, max = o.max, height = o.height,
        onText = function(text) Card:Set(o.field, text, true) end,
        onEnter = function() Card:Save() end,

        onEscape = function()
            if instant() and not Card.form then
                Card.draft[o.field] = nil
                if o.field == "reason" then Card.own = nil end
            end
            return false
        end })
    box.edit:HookScript("OnEditFocusLost", function()
        if instant() and not Card.form and Card:Dirty() then Card:Save() end
        Main:Later()
    end)

    function box:Fill(text) if not self.edit:HasFocus() then self:Set(text) end end
    Card.inputs = Card.inputs or {}
    Card.inputs[#Card.inputs + 1] = box
    return box
end
function Card.Label(parent, text) return ui:Text(parent, text, 12, "muted") end

function Card.Notes(parent, o)
    local box = Card.Input(parent, o)
    box.cover = ui:Link(parent, { text = V3.L["Hidden (streamer mode) - show"], onClick = function()
        Card.revealed = true
        Card:Draw()
        box.edit:SetFocus()
    end })
    Card.covers = Card.covers or {}
    Card.covers[#Card.covers + 1] = box.cover
    function box:PutAt(at, text)
        if Names.Streaming() and not Card.form and not Card.revealed and not self.edit:HasFocus() and text ~= "" then
            return at:Put(self.cover, 8, self.cover:Fit(at.width))
        end
        at:Put(self, 8); self:Fill(text)
    end
    return box
end
function Card.Switch(parent, text, onToggle)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(24)
    r.label = ui:Text(r, text, 13, "text")
    r.label:SetPoint("LEFT"); r.label:SetPoint("RIGHT", -48, 0)
    r.label:SetWordWrap(false)
    r.switch = ui:Switch(r, { onToggle = onToggle })
    r.switch:SetPoint("RIGHT")
    return r
end

local at = { now = {} }

function at:Made(parts)
    for _, r in pairs(parts) do
        if type(r) == "table" then
            if r.Hide then self.now[r] = true else self:Made(r) end
        end
    end
end
function at:Begin(parent, width)
    self.parent, self.width, self.y = parent, width, 0
    self.before, self.now = self.now, {}
end
function at:End()
    for r in pairs(self.before) do if not self.now[r] then r:Hide() end end
end
function at:Show(r)
    self.now[r] = true
    r:Show()
end

function at:Put(r, gap, height)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -self.y)
    r:SetWidth(self.width)
    self:Show(r)
    self.y = self.y + (height or r:GetHeight()) + (gap or 6)
end
function at:Text(fs, text, gap)
    fs:SetText(text)
    fs:SetWidth(self.width)
    self:Put(fs, gap, math.ceil(ui:TextHeight(fs)))
end

function at:Row(list, gap)
    for _, r in ipairs(list) do self:Show(r) end
    self.y = self.y + ui:Flow(list, self.width, 0, self.y) + (gap or 8)
end
function at:Half(a, b, gap, height)
    local half = (self.width - 8) / 2
    for i, r in ipairs({ a, b }) do
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", (i - 1) * (half + 8), -self.y)
        r:SetWidth(half)
        self:Show(r)
    end
    self.y = self.y + (height or a:GetHeight()) + (gap or 6)
end

local function build()
    local L = V3.L
    local f = CreateFrame("Frame", nil, UIParent)
    f:Hide()
    f.scroll = ui:Scroll(f)
    local c = f.scroll.child
    f.class = V3.ClassIcon(c, 20)
    f.name = ui:Text(c, "", 19, "text")
    f.name:SetWordWrap(true)
    f.realm = ui:Text(c, "", 12, "muted")
    f.close = ui:Icon(c, { image = "close", size = 24, tip = L["Close"], onClick = function() Card:Close() end })
    f.noList = ui:Text(c, L["On no list"], 12, "muted")
    f.badges = {}
    f.line = ui:Line(c)
    f.copy = ui:Button(c, { text = L["Copy name"], onClick = function() Actions.Copy(Main.selected, Card.who) end })
    f.exists = ui:Button(c, { text = L["Still there?"], onClick = function() Card:CheckExists() end })
    f.existsText = ui:Text(c, "", 12, "muted")
    f.existsText:SetWordWrap(true)

    f.bar = CreateFrame("Frame", nil, f)
    f.bar:SetHeight(FOOT)
    f.bar:SetPoint("BOTTOMLEFT"); f.bar:SetPoint("BOTTOMRIGHT")
    local line = ui:Line(f.bar)
    line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT")
    f.save = ui:Button(f.bar, { text = L["Save"], style = "pri", onClick = function() Card:Save() end })
    f.save:SetPoint("LEFT", 14, 0)
    f.cancel = ui:Button(f.bar, { text = "", onClick = function() Card:Discard() end })
    f.cancel:SetPoint("LEFT", f.save, "RIGHT", 8, 0)

    for _, s in ipairs(sections) do
        s.line = ui:Line(c)

        local t = CreateFrame("Button", nil, c)
        t:SetHeight(22)
        t.arrow = ui:Image(t, "down", 12, "muted"); t.arrow:SetPoint("LEFT", 0, 0)
        s.head = ui:Text(t, L[s.title], 14, "accent"); s.head:SetPoint("LEFT", 18, 0); s.head:SetWordWrap(false)
        t.sum = ui:Text(t, "", 12, "muted"); t.sum:SetPoint("LEFT", s.head, "RIGHT", 6, 0); t.sum:SetWordWrap(false)
        t:SetScript("OnEnter", function() ui:Paint(t.arrow, "tint", "accent") end)
        t:SetScript("OnLeave", function() ui:Paint(t.arrow, "tint", "muted") end)
        t:SetScript("OnClick", function() Card:Fold(s.key, not s.open) end)
        s.toggle = t
        s.action = ui:Link(c, { text = "", onClick = function() s.act() end })
        s.parts = s.make(c)
    end
    f.title = ui:Text(c, L[form.title], 19, "text")
    f.form = form.make(c)
    at:Made({ f.class, f.name, f.realm, f.close, f.noList, f.line, f.copy, f.exists, f.existsText, f.title, f.form })
    for _, s in ipairs(sections) do at:Made({ s.line, s.toggle, s.action, s.parts }) end
    at:Made(Card.covers or {})
    Card.frame = f
end

function Card:Attach(host)
    if not self.frame then build() end
    if self.host ~= host then
        self.host = host
        self.frame:SetParent(host)
        self.frame:ClearAllPoints()
        self.frame:SetAllPoints(host)
    end
    self.frame:Show()
end

function Card.Badges(who)
    local t = {}
    for _, s in ipairs(sections) do
        if s.badge and (not s.shown or s.shown(who) ~= false) then
            local text, color = s.badge(who)
            if text then t[#t + 1] = { text, color } end
        end
    end
    return t
end

local function head(f, who)
    local dock = V3.Settings.Get("look.card") == "dock"
    f.close:SetShown(dock)
    f.close:ClearAllPoints(); f.close:SetPoint("TOPRIGHT", f.scroll.child, "TOPLEFT", at.width + 4, 4)
    if dock then at:Show(f.close) end
    local x = 0
    if f.class:Class(who.class) then
        at:Show(f.class)

        f.class:ClearAllPoints(); f.class:SetPoint("TOPLEFT", 0, 1)
        x = 26
    end
    f.name:SetText(Names.Display(who.name, nil, V3.Settings.Get("list.classColor") and Classes.Hex(who.class) or nil))
    f.name:SetWidth(at.width - x - (dock and 28 or 0))
    f.name:ClearAllPoints(); f.name:SetPoint("TOPLEFT", x, 0)
    at:Show(f.name)
    at.y = math.ceil(ui:TextHeight(f.name)) + 4
    if V3.flavor ~= "forever" and not Names.Streaming() then at:Text(f.realm, who.realm or "", 6) end
    local row = {}
    for i, m in ipairs(Card.Badges(who)) do
        f.badges[i] = f.badges[i] or ui:Badge(f.scroll.child)
        f.badges[i]:Set(m[1], m[2])
        row[i] = f.badges[i]
    end
    if #row > 0 then at:Row(row, 4) else at:Text(f.noList, f.noList:GetText(), 4) end
end

local byHand, handFor = {}, nil

local function pageNow() return Main.query ~= "" and "search" or Main.page end

local function opened(list, who)
    local open, page = {}, pageNow()
    for _, s in ipairs(list) do
        for _, p in ipairs(s.pages or {}) do if p == page then open[s.key] = true end end
    end
    if next(open) then return open end
    for _, s in ipairs(list) do
        if s.listed and s.listed(who) then open[s.key] = true; return open end
    end
    if list[1] then open[list[1].key] = true end
    return open
end

function Card:Fold(key, open)
    byHand[key] = open and true or false
    self:Draw()
end

local function arrow(t, open)
    if open then t:SetTexCoord(0, 1, 0, 1) else t:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1) end
end

local function drawSection(s, who, open)
    s.open = open
    at.y = at.y + 4
    at:Put(s.line, 8, 1)
    local text, act
    if s.link and open then text, act = s.link(who) end
    local room = at.width
    if text then
        s.act = act
        s.action:Label(text)
        s.action:ClearAllPoints(); s.action:SetPoint("TOPRIGHT", at.parent, "TOPLEFT", at.width, -at.y - 2)
        at:Show(s.action)
        room = room - s.action:GetWidth() - 8
    end
    local t = s.toggle
    arrow(t.arrow, open)
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", 0, -at.y + 2); t:SetWidth(room)
    at:Show(t)
    s.head:SetWidth(0)
    local headW = math.min(ui:TextWidth(s.head) + 2, room - 18)
    s.head:SetWidth(headW)
    local sum = not open and s.summary and s.summary(who) or nil
    t.sum:SetText(sum and "· " .. sum or "")
    t.sum:SetWidth(math.max(1, room - 18 - headW - 6))
    t.sum:SetShown(sum ~= nil)
    at.y = at.y + 24
    if open then s.draw(s.parts, at, who) end
end

local checks = {}

function Card:CheckExists()
    local who = self.who
    if not who or checks[who.key] == "busy" then return end
    checks[who.key] = "busy"
    self:Draw()
    V3.Ignore.CheckExists(who.name, who.realm, function(exists, why)
        checks[who.key] = exists == nil and why or exists
        Card:Draw()
    end)
end

local function existsText(who)
    local L, c = V3.L, checks[who.key]
    local gone = V3.db and V3.db.ignore.deleted[who.key]
    if c == "busy" then return L["Checking..."] end
    if c == true then return L["Still exists."] end
    if gone then return L["No longer exists, says the game (%s)."]:format(V3.FormatDate(gone)) end
    if c == "ignore list full" then return L["Your ignore list is full: NBK can't check."] end
    if c == "no answer" or c == "not available" then return L["The game did not answer. Try again later."] end
    return nil
end

function Card:Draw()
    local f = self.frame
    if not f or not f:IsVisible() then return end
    local L = V3.L
    local bar = self.form ~= nil or self:Dirty()
    f.bar:SetShown(bar)
    f.save:Measure()
    f.cancel:Label(self.form and L["Cancel"] or L["Discard"])
    f.scroll:ClearAllPoints()
    f.scroll:SetPoint("TOPLEFT", 14, -12); f.scroll:SetPoint("BOTTOMRIGHT", -22, bar and FOOT + 6 or 8)

    local c = f.scroll.child
    at:Begin(c, f:GetWidth() - 36)
    c:SetWidth(at.width)
    local ok, err = pcall(function()
        if self.form then
            at:Text(f.title, f.title:GetText(), 10)
            form.draw(f.form, at, self.form)
            return
        end
        self.who = player(Main.selected, self.who)
        head(f, self.who)

        local now = tostring(Main.selected) .. "|" .. tostring(pageNow())
        if now ~= handFor then byHand, handFor = {}, now end
        local list = {}
        for _, s in ipairs(sections) do
            if not s.shown or s.shown(self.who) ~= false then list[#list + 1] = s else s.open = nil end
        end
        local rule = opened(list, self.who)
        for _, s in ipairs(list) do
            local open = byHand[s.key]
            if open == nil then open = rule[s.key] == true end
            drawSection(s, self.who, open)
        end
        at.y = at.y + 4
        at:Put(f.line, 8, 1)
        local canCheck = V3.Ignore.Available() and ERR_IGNORE_NOT_FOUND ~= nil
        at:Row(canCheck and { f.copy, f.exists } or { f.copy }, 4)
        local said = existsText(self.who)
        if said then at:Text(f.existsText, said, 4) end
    end)
    at:End()
    f.scroll:Fit(at.y)
    if not ok then V3.Error(err) end
end
