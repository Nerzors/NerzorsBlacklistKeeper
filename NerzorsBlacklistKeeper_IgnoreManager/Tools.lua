local V3 = _G.NBK
if not V3 then return end
local ui, Main, Names, Ignore, Manager = V3.UI, V3.Main, V3.Names, V3.Ignore, V3.IgnoreManager

local Tools = {}
V3.IgnoreTools = Tools

local WIDTH, HEIGHT, PAD, TOP, ROW = 560, 500, 26, 56, 38

local function charOf(charKey)
    for _, c in ipairs(Manager.Chars()) do if c.key == charKey then return c end end
end

local function say(text, undo)
    if Main.frame and Main.frame:IsShown() then Main:Say(text, undo) else V3.Print(text) end
end

local function nothing(text)
    ui:Confirm({ id = "ignoreTools", title = V3.L["Ignore manager"], text = text, yes = false, no = V3.L["OK"] })
end

local T = { ticked = {} }
local f

local function adding()
    local n = 0
    for _, t in ipairs(T.targets or {}) do if T.ticked[t.c.key] then n = n + #t.add end end
    return n
end

local function state(t)
    local L, parts = V3.L, {}
    if #t.add > 0 then parts[#parts + 1] = L["%d new"]:format(#t.add) end
    if t.have > 0 then parts[#parts + 1] = L["%d already there"]:format(t.have) end
    if #t.noRoom > 0 then parts[#parts + 1] = L["%d do not fit"]:format(#t.noRoom) end
    if #parts == 0 then parts[1] = L["nobody to add"] end
    local when = t.c.me and L["right away"] or L["at its next login"]
    return ("%s · %d / %d · %s"):format(table.concat(parts, ", "), t.used, Ignore.CAP, when)
end

local function makeRow()
    local r = CreateFrame("Button", nil, f.scroll.child)
    r:SetHeight(ROW)
    r.bg = ui:Fill(r, "BACKGROUND", "hover", 0); r.bg:SetAllPoints()
    r.check = ui:Check(r, { onToggle = function() r:Toggle() end })
    r.check:SetPoint("LEFT", 6, 0)
    r.name = ui:Text(r, "", 13, "text"); r.name:SetPoint("TOPLEFT", 32, -3); r.name:SetWordWrap(false)
    r.state = ui:Text(r, "", 12, "muted"); r.state:SetPoint("TOPLEFT", 32, -20); r.state:SetWordWrap(false)
    function r:Toggle()
        local key = self.t and #self.t.add > 0 and self.t.c.key
        if not key then return end
        T.ticked[key] = not T.ticked[key] or nil
        Tools.Draw()
    end
    r:SetScript("OnClick", function(s) s:Toggle() end)
    r:SetScript("OnEnter", function(s) if s.t and #s.t.add > 0 then ui:Paint(s.bg, "fill", "hover", 1) end end)
    r:SetScript("OnLeave", function(s) ui:Paint(s.bg, "fill", "hover", 0) end)
    return r
end

local function sources()
    local t = {}
    for _, c in ipairs(Manager.Chars()) do
        t[#t + 1] = { c.key, ("%s  (%d)"):format(Manager.CharName(c), #Manager.Source(c.key)) }
    end
    return t
end

local function build()
    local L = V3.L
    f = ui:Window({ name = "IgnoreTargets", title = "", width = WIDTH, height = HEIGHT, key = "ignoreTargets",
        draw = function() Tools.Draw() end })
    f:Place("CENTER", 0, 40)
    Tools.frame = f
    f.fromLabel = ui:Text(f, L["From:"], 13, "text")
    f.fromLabel:SetPoint("TOPLEFT", PAD, -TOP - 6)
    f.from = ui:Dropdown(f, { width = 280, options = sources, onSelect = function(key) Tools.Copy(key) end })
    f.from:SetPoint("LEFT", f.fromLabel, "RIGHT", 10, 0)
    f.source = ui:Text(f, "", 13, "text"); f.source:SetPoint("TOPLEFT", PAD, -TOP - 6); f.source:SetWordWrap(false)
    f.hint = ui:Text(f, "", 12, "muted"); f.hint:SetWordWrap(true)
    f.scroll = ui:Scroll(f)
    f.rows = {}
    f.all = ui:Button(f, { text = "", onClick = function()
        local all = true
        for _, t in ipairs(T.targets) do if #t.add > 0 and not T.ticked[t.c.key] then all = false end end
        for _, t in ipairs(T.targets) do if #t.add > 0 then T.ticked[t.c.key] = (not all) or nil end end
        Tools.Draw()
    end })
    f.all:SetPoint("BOTTOMLEFT", PAD, 18)
    f.go = ui:Button(f, { text = "", style = "pri", onClick = function() Tools.Go() end })
    f.go:SetPoint("BOTTOMRIGHT", -PAD, 18)
    f.cancel = ui:Button(f, { text = L["Cancel"], onClick = function() f:Hide() end })
    f.cancel:SetPoint("RIGHT", f.go, "LEFT", -8, 0)
end

local function open(mode, list, skip, src, skipped)
    if not f then build() end
    T.mode, T.list, T.src, T.skipped = mode, list, src, skipped or 0
    T.targets = Manager.Targets(list, skip)
    T.ticked = {}

    if mode == "import" then
        for _, t in ipairs(T.targets) do if t.c.me and #t.add > 0 then T.ticked[t.c.key] = true end end
    end
    f.scroll:Top()
    if f:IsShown() then Tools.Draw() else f:Show() end
end

function Tools.Draw()
    if not f or not f:IsShown() then return end
    local L, copy = V3.L, T.mode == "copy"
    f:SetTitle(copy and L["Copy ignore list"] or L["Import ignore list"])
    f.fromLabel:SetShown(copy); f.from:SetShown(copy); f.source:SetShown(not copy)
    if copy then
        f.from:Set(T.src)
    else
        local text = L["From the text: %d players"]:format(#T.list)
        if T.skipped > 0 then text = text .. " · " .. L["left out: %d (twice, or no longer exist)"]:format(T.skipped) end
        f.source:SetText(text); f.source:SetWidth(WIDTH - 2 * PAD)
    end
    f.hint:SetText(copy and L["Adds the players ignored on that character to the ticked ones. Nothing is removed there."]
        or L["Adds the players of the text to the ticked characters. Nothing is removed there."])
    f.hint:SetWidth(WIDTH - 2 * PAD)
    f.hint:ClearAllPoints(); f.hint:SetPoint("TOPLEFT", PAD, -TOP - 40)
    local y = TOP + 40 + math.ceil(ui:TextHeight(f.hint)) + 12
    f.scroll:ClearAllPoints(); f.scroll:SetPoint("TOPLEFT", PAD, -y); f.scroll:SetPoint("BOTTOMRIGHT", -PAD - 12, 60)
    local w = WIDTH - 2 * PAD - 12
    f.scroll.child:SetWidth(w)
    for i, t in ipairs(T.targets) do
        local r = f.rows[i] or makeRow()
        f.rows[i], r.t = r, t
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW); r:SetWidth(w)
        local name = Manager.CharName(t.c)
        r.name:SetText(t.c.me and L["%s (this one)"]:format(name) or name); r.name:SetWidth(w - 40)
        r.state:SetText(state(t)); r.state:SetWidth(w - 40)
        ui:Paint(r.state, "text", #t.noRoom > 0 and "danger" or "muted")
        local usable = #t.add > 0
        r.check:Set(T.ticked[t.c.key]); r.check:Usable(usable)
        r:SetAlpha(usable and 1 or 0.55)
        r:Show()
    end
    for i = #T.targets + 1, #f.rows do f.rows[i]:Hide() end
    f.scroll:Fit(#T.targets * ROW)
    local all, some = true, false
    for _, t in ipairs(T.targets) do
        if #t.add > 0 then some = true; if not T.ticked[t.c.key] then all = false end end
    end
    f.all:Label(some and all and L["None"] or L["All"]); f.all:Usable(some)
    local n = adding()
    f.go:Label((copy and L["Copy (%d)"] or L["Import (%d)"]):format(n)); f.go:Usable(n > 0)
end

function Tools.Go()
    local L = V3.L
    if adding() == 0 then return end
    local done, planned, noRoom, undo = Manager.Apply(T.targets, T.ticked)
    f:Hide()
    local text = (T.mode == "copy" and L["Copy list: %d ignored here, %d planned"] or L["Import: %d ignored here, %d planned"]):format(done, planned)
    if noRoom > 0 then text = text .. ", " .. L["%d did not fit"]:format(noRoom) end
    say(text, undo)
end

function Tools.Copy(charKey)
    local L, chars = V3.L, Manager.Chars()
    if #chars < 2 then return nothing(L["Copying needs a second character. Log in with it once first."]) end
    if not charKey or not charOf(charKey) then
        charKey = nil
        for _, c in ipairs(chars) do if not charKey and #Manager.Source(c.key) > 0 then charKey = c.key end end
    end
    if not charKey then return nothing(L["None of your characters has anyone on its ignore list yet."]) end
    open("copy", Manager.Source(charKey), charKey, charKey)
end

function Tools.Import(parsed)
    local list, skipped = Manager.FromText(parsed)
    open("import", list, nil, nil, skipped)
end

function Tools.Export(from, keys)
    local L, title = V3.L, nil
    if from == "*" then
        title = L["Ignore lists of all characters"]
    else
        local c = charOf(from)
        title = L["Ignore list of %s"]:format(c and Manager.CharName(c) or tostring(from))
    end
    V3.ExchangeWindow:Open("export", keys, "ignore", { from = from, title = title })
end

function Tools.ShowStale(filter) Main:Open("ignore", { view = "all", filter = filter or "stale" }) end

function Tools.Cleanup()
    local L, months = V3.L, Manager.Months()
    local age, gone, stale = V3.Cleanup.Age(months), {}, {}
    for key, r in pairs(Manager.Players()) do
        if r.gone then gone[#gone + 1] = key
        elseif not r.entry and Manager.IsStale(r, months) then stale[#stale + 1] = { key = key, name = r.name, realm = r.realm } end
    end
    if #gone + #stale == 0 then
        return nothing(L["Nothing to clean up: nobody who no longer exists, and nobody ignored for over %s whom NBK hasn't seen since."]:format(age))
    end
    local lines, checks, kinds = { L["Clean up the ignore lists of your characters?"] }, {}, {}
    if #gone > 0 then
        lines[#lines + 1] = L["Who no longer exists: the game takes them off a list at that character's next login. NBK forgets them now."]
        checks[#checks + 1] = { L["Forget who no longer exists (%d)"]:format(#gone), true }; kinds[#kinds + 1] = "gone"
    end
    if #stale > 0 then
        lines[#lines + 1] = L["Not seen for a long time: ignored for over %s, and NBK hasn't seen them since. Off this character's list at once, off the others at their next login."]:format(age)
        checks[#checks + 1] = { L["Remove everywhere who was not seen for %s (%d)"]:format(age, #stale), true }; kinds[#kinds + 1] = "stale"
    end
    lines[#lines + 1] = L["Players on your blacklist stay."]
    ui:Confirm({
        id = "ignoreCleanup", title = L["Clean up"], danger = true, yes = L["Clean up"], no = L["Cancel"],
        text = table.concat(lines, "\n\n"), checks = checks,
        extra = L["Show them"], onExtra = function() Tools.ShowStale(#stale > 0 and "stale" or "gone") end,
        onYes = function(_, states)
            local undos, parts = {}, {}
            for i, kind in ipairs(kinds) do
                if states[i] then
                    if kind == "gone" then
                        local _, undo = Manager.ForgetGone(gone)
                        undos[#undos + 1] = undo
                        parts[#parts + 1] = L["%d forgotten"]:format(#gone)
                    else
                        local now, planned, _, undo = Manager.Everywhere(stale, false)
                        undos[#undos + 1] = undo
                        parts[#parts + 1] = L["%d removed now, %d planned"]:format(now, planned)
                    end
                end
            end
            if #undos == 0 then return end
            say(L["Cleaned up: %s"]:format(table.concat(parts, ", ")), function()
                for i = #undos, 1, -1 do undos[i]() end
            end)
        end,
    })
end

function Tools.Menu(anchor, view)
    local L, here = V3.L, view == "char" and Names.PlayerFull() or nil
    ui:Menu(anchor, {
        { text = L["Copy list..."], onClick = function() Tools.Copy(here) end },
        { text = L["Clean up..."], onClick = Tools.Cleanup },
        { separator = true },
        { text = L["Export..."], onClick = function() Tools.Export(here or "*") end },
        { text = L["Import..."], onClick = function() V3.ExchangeWindow:Open("import") end },
    }, 200)
end
V3.IgnorePage.tools = Tools.Menu

local function keyOf(e) return (Names.Key(e.name, e.realm)) end

V3.Exchange.Register("ignore", {
    name = "Ignore", label = "Ignore list", hidden = true,
    entries = function(o) return Manager.ExportEntries(o.from or Names.PlayerFull()) end,
    meta = function(o) return { from = o.from or Names.PlayerFull() } end,
    key = keyOf,
    has = function(key) return Ignore.Find(key) ~= nil end,
    record = function(e) return { name = e.name, realm = e.realm ~= "" and e.realm or nil, addedAt = e.first } end,
    plain = function(fields)
        if not fields[1] or fields[1] == "" then return false end
        return { name = fields[1], realm = fields[2], addedAt = tonumber(fields[3]) }
    end,
    parse = function(r)
        if type(r.name) ~= "string" or r.name == "" then return nil end
        local realm = type(r.realm) == "string" and r.realm or ""

        if (r.name .. realm):find("[|%c]") or (V3.flavor ~= "forever" and r.name:find("%S%s+%S")) then return nil end
        local at = type(r.addedAt) == "number" and r.addedAt or 0
        return { name = r.name, realm = realm, first = at > 0 and at <= time() and at or nil }
    end,
    importer = Tools.Import,
})
