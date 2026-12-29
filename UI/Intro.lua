local _, V3 = ...
local ui, S, Modules = V3.UI, V3.Settings, V3.Modules

local Intro = {}
V3.Intro = Intro

local WIDTH, HEIGHT, CW = 880, 600, 820
local f, st

local FOREVER = V3.flavor == "forever"
local PRESETS = {
    { key = "core", icon = "intro-core", name = "Just the blacklist", text = "Add players and get warned. All modules off.", mods = {} },
    { key = "group", icon = "intro-group", name = "Groups and dungeons", text = "See whom you play with, and remember good players.", mods = { "groupFinder", "people" } },
    { key = "quiet", icon = "intro-quiet", name = "Quiet in the chat", text = "Filter words and keep the ignore lists in hand.", mods = { "chat", "ignoreManager" } },
    { key = "all", icon = "intro-all", name = "Everything", text = "All modules on. You can change it any time.", mods = { "groupFinder", "people", "chat", "ignoreManager", "sync" } },
}

local CORE = { key = "core", name = "Blacklist", icon = "nav-blacklist" }
local ABOUT = {
    core = { what = "Add players, with a reason and a note. NBK warns you when you meet them again.",
        where = "Main window, \"Blacklist\", and right-click on a player",
        rows = { { "Morthak", "leaves the dungeon", "danger" }, { "Grimtooth", "insults others", "danger" } } },
    groupFinder = { what = FOREVER and "Marks groups in the group finder when their leader or a member is on your blacklist."
            or "Marks groups in the group finder whose leader is on your blacklist, and warns about applicants.",
        where = "Right in the group finder", rows = { { "Morthak", FOREVER and "" or "The Necrotic Wake", "danger" }, { "Elunara", FOREVER and "" or "Ara-Kara" }, { "Brunhild", "", "ok", 5 } } },
    people = { what = "Who was in your groups lately, and good players with stars and a note: the counterpart to the blacklist.",
        where = "Main window, \"Recent groups\" and \"Remember\"", rows = { { "Brunhild", "", "ok", 5 }, { "Elunara", "10 min. ago" }, { "Siv", "", "ok", 4 } } },
    chat = { what = "Hides or censors messages with words you choose, and keeps the messages of muted players.",
        where = "Settings, \"Chat & requests\", and main window, \"Messages\"", rows = { { "Trade: selling ****** cheap!", "" }, { "1 message of Morthak hidden", "" }, { "Siv: Who's coming?", "" } } },
    ignoreManager = { what = "Shows the ignore lists of all your characters and plans changes for their next login.",
        where = "Main window, \"Ignore list\", \"All characters\"", rows = { { "Nerzor (this one)", "ignored" }, { "Alt", "planned" }, { "Bank alt", "-" } } },
    sync = { what = "Shares blacklist entries with friends or your guild.",
        where = "Settings, \"Sync\", and /nbk share", rows = { { "To your guild", "24 entries" }, { "From Siv", "3 new", "ok" } } },
}

local QUESTIONS = {
    { key = "warn", name = "Warning in the group", text = "When someone of your blacklist is in your group",
        choices = { { "all", "Window + sound" }, { "chat", "Chat only" }, { "off", "Off" } },
        get = function() return not S.Get("warn.group") and "off" or (S.Get("warn.popup") or S.Get("warn.sound")) and "all" or "chat" end,
        set = function(v)
            S.Set("warn.group", v ~= "off")
            if v ~= "off" then S.Set("warn.popup", v == "all"); S.Set("warn.sound", v == "all"); S.Set("warn.chat", true) end
        end },
    { key = "mute", name = "Mute new entries", text = "Their chat messages are hidden", choices = { { "on", "Yes" }, { "off", "No" } },
        get = function() return S.Get("mute.new") and "on" or "off" end, set = function(v) S.Set("mute.new", v == "on") end },
    { key = "ignore", name = "When you ignore someone", text = "Should the player go on the blacklist too?", choices = { { "ask", "Ask" }, { "auto", "Always" }, { "off", "Never" } },
        get = function() return S.Get("ignore.autoImport") and "auto" or S.Get("ignore.ask") and "ask" or "off" end,
        set = function(v) S.Set("ignore.autoImport", v == "auto"); S.Set("ignore.ask", v == "ask") end,
        shown = function() return V3.Ignore.Available() end },
    { key = "tip", name = "Note in the tooltip", text = "Reason and notes when you point at a player", choices = { { "on", "Yes" }, { "off", "No" } },
        get = function() return S.Get("tooltip.enabled") and "on" or "off" end, set = function(v) S.Set("tooltip.enabled", v == "on") end },

    { key = "visible", name = "Tell others about NBK", text = "Show other NBK users that I have NBK (for sync)", choices = { { "on", "Yes" }, { "off", "No" } },
        get = function() return S.Get("sync.visible") and "on" or "off" end, set = function(v) S.Set("sync.visible", v == "on") end,
        shown = function() return st ~= nil and st.on.sync == true end },
}

local NEWS = {
    { "nav-home", "A start page with your group and your latest entries" },
    { "nav-blacklist", "The player card: everything about a player in one place" },
    { "nav-look", "Settings ordered by task, with a search" },
    { "side-collapse", "A sidebar that folds, or tabs on top if you like" },
}

local function state() return V3.db.state end

local function installed()
    local t = {}
    for _, m in ipairs(Modules.LIST) do if Modules.Installed(m) then t[#t + 1] = m end end
    return t
end
local function questions()
    local t = {}
    for _, q in ipairs(QUESTIONS) do if not q.shown or q.shown() then t[#t + 1] = q end end
    return t
end

local function steps()
    local t, any = { "welcome" }, #installed() > 0
    if any and st.who ~= "update" then t[#t + 1] = "use" end
    if any then t[#t + 1] = "modules" end
    if st.who ~= "update" then t[#t + 1] = "options" end
    t[#t + 1] = "done"
    return t
end
local function index()
    local l = steps()
    for i, s in ipairs(l) do if s == st.step then return i, l end end
    st.step = "welcome"
    return 1, l
end

local function changes()
    local L, on, off = V3.L, {}, {}
    for _, m in ipairs(installed()) do
        local want, now = st.on[m.key] and true or false, Modules.Loaded(m)
        if want and not now then on[#on + 1] = L[m.name] elseif now and not want then off[#off + 1] = L[m.name] end
    end
    return on, off
end
local function language() return st.who ~= "update" and V3.Locale.Resolve(st.lang) ~= V3.Locale.Current() end
local function reloads() local on, off = changes(); return #on + #off > 0 or language() end

local function themes()
    local L = V3.L
    local t = { { "auto", L["Automatic (this client's own)"] } }
    for _, key in ipairs(V3.THEME_ORDER) do t[#t + 1] = { key, L[V3.THEMES[key].label] } end
    return t
end
local function languages()
    local L = V3.L
    local t = { { "auto", L["Automatic"] } }
    for _, l in ipairs(V3.Locale.Available()) do t[#t + 1] = { l[1], l[2], V3.Locale.Font(l[1]) } end
    return t
end

local function preview(parent, w, h)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(w, h)
    ui:Fill(p, "BACKGROUND", "base"):SetAllPoints()
    ui:Border(p, "line")
    p.rows = {}
    for i = 1, 3 do
        local r = CreateFrame("Frame", nil, p)
        r:SetHeight(26)
        ui:Fill(r, "BACKGROUND", "panel"):SetAllPoints()
        r.mark = ui:Fill(r, "ARTWORK", "danger"); r.mark:SetWidth(3); r.mark:SetPoint("TOPLEFT"); r.mark:SetPoint("BOTTOMLEFT")
        r.left = ui:Text(r, "", 13, "text"); r.left:SetPoint("LEFT", 10, 0); r.left:SetWordWrap(false)
        r.right = ui:Text(r, "", 12, "muted", "RIGHT"); r.right:SetPoint("RIGHT", -8, 0); r.right:SetWordWrap(false)
        r.stars = ui:Stars(r, { size = 13 }); r.stars:SetPoint("RIGHT", -8, 0)
        p.rows[i] = r
    end
    function p:Set(about)
        local L, n = V3.L, about.rows and #about.rows or 0
        for i, r in ipairs(self.rows) do
            local d = about.rows and about.rows[i]
            r:SetShown(d ~= nil)
            if d then
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", 10, -(h - n * 30 + 4) / 2 - (i - 1) * 30); r:SetWidth(w - 20)
                r.left:SetText(L[d[1]]); r.right:SetText(d[2] ~= "" and L[d[2]] or "")
                r.mark:SetShown(d[3] ~= nil)
                if d[3] then ui:Paint(r.mark, "fill", d[3] == "ok" and "accent" or d[3]) end
                ui:Paint(r.left, "text", d[3] == "danger" and "danger" or d[3] == "ok" and "accent" or "text")
                r.left:SetWidth(w - 40 - (d[4] and 80 or 100))
                r.right:SetWidth(math.max(20, 90))
                r.stars:SetShown(d[4] ~= nil); r.right:SetShown(d[4] == nil)
                if d[4] then r.stars:Set(d[4]) end
            end
        end
    end
    return p
end

local function build()
    local L = V3.L
    f = ui:Window({ name = "Intro", title = "Nerzors Blacklist Keeper", width = WIDTH, height = HEIGHT, crest = true, key = "intro",
        draw = function() Intro.Draw() end })
    Intro.frame = f
    f:Place("CENTER", 0, 20)

    f.close:SetScript("OnClick", function() Intro.Skip() end)

    f.head = ui:Text(f, "", 24, "accent", "CENTER"); f.head:SetPoint("TOP", 0, -62)
    f.sub = ui:Text(f, "", 14, "muted", "CENTER"); f.sub:SetPoint("TOP", 0, -96); f.sub:SetWidth(660)
    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", 30, -136); f.body:SetPoint("BOTTOMRIGHT", -30, 66)
    local function page() local p = CreateFrame("Frame", nil, f.body); p:SetAllPoints(); p:Hide(); return p end
    f.pages = { welcome = page(), use = page(), modules = page(), options = page(), done = page() }

    local p = f.pages.welcome
    p.news = {}
    for i, d in ipairs(NEWS) do
        local r = CreateFrame("Frame", nil, p)
        r:SetSize(560, 48); r:SetPoint("TOP", 0, -(i - 1) * 58 - 30)
        ui:Fill(r, "BACKGROUND", "panel"):SetAllPoints()
        ui:Image(r, d[1], 24, "accent"):SetPoint("LEFT", 16, 0)
        r.text = ui:Text(r, L[d[2]], 14, "text"); r.text:SetPoint("LEFT", 56, 0); r.text:SetWidth(490)
        p.news[i] = r
    end

    p.all = ui:Link(p, { text = L["See everything that is new"], size = 13, key = "accent", onClick = function() V3.News.Open() end })
    p.all:SetPoint("TOP", 0, -#NEWS * 58 - 40)
    p.langL = ui:Text(p, L["Language"], 13, "muted"); p.langL:SetPoint("TOPLEFT", CW / 2 - 130, -60)
    p.lang = ui:Dropdown(p, { width = 260, options = languages, onSelect = function(v) st.lang = v; Intro.Draw() end })
    p.lang:SetPoint("TOPLEFT", CW / 2 - 130, -80)
    p.themeL = ui:Text(p, L["Design"], 13, "muted"); p.themeL:SetPoint("TOPLEFT", CW / 2 - 130, -128)

    p.theme = ui:Dropdown(p, { width = 260, options = themes, onSelect = function(v) S.Set("look.theme", v) end })
    p.theme:SetPoint("TOPLEFT", CW / 2 - 130, -148)
    p.langNote = ui:Text(p, L["The language counts after reloading at the end."], 12, "muted"); p.langNote:SetPoint("TOPLEFT", CW / 2 - 130, -196)
    p.langNote:SetWidth(400)
    p.core = ui:Text(p, L["Core-Only: you see only what is installed. Modules come with the All-in-One edition."], 13, "muted", "CENTER")
    p.core:SetPoint("TOP", 0, -300); p.core:SetWidth(520)

    p = f.pages.use
    p.rows = {}
    for i, d in ipairs(PRESETS) do
        local b = CreateFrame("Button", nil, p)
        b:SetSize(560, 62); b:SetPoint("TOP", 0, -(i - 1) * 74 - 10)
        b.bg = ui:Fill(b, "BACKGROUND", "panel"); b.bg:SetAllPoints()
        b.border = ui:Border(b, "line")
        b.radio = ui:Image(b, "diamond-empty", 18, "accent"); b.radio:SetPoint("LEFT", 16, 0)
        b.icon = ui:Image(b, d.icon, 28, "accent"); b.icon:SetPoint("LEFT", 44, 0)
        b.name = ui:Text(b, L[d.name], 15, "text"); b.name:SetPoint("TOPLEFT", 86, -12)
        b.text = ui:Text(b, L[d.text], 13, "muted"); b.text:SetPoint("TOPLEFT", 86, -35); b.text:SetWidth(460)
        b.preset = d
        function b:Look()
            local on = st.preset == d.key
            ui:Paint(self.bg, "fill", (on or self.over) and "hover" or "panel")
            self.border(on and "accent" or "line")
            self.radio:SetTexture(ui:File(on and "diamond" or "diamond-empty"))
        end
        b:SetScript("OnEnter", function(s) s.over = true; s:Look() end)
        b:SetScript("OnLeave", function(s) s.over = false; s:Look() end)
        b:SetScript("OnClick", function() Intro.Preset(d.key) end)
        p.rows[i] = b
    end

    p = f.pages.modules
    p.tiles = {}
    for i = 1, #Modules.LIST + 1 do
        local t = CreateFrame("Button", nil, p)
        t:SetSize((CW - 30) / 4, 62)
        t.bg = ui:Fill(t, "BACKGROUND", "panel"); t.bg:SetAllPoints()
        t.border = ui:Border(t, "line")
        t.image = ui:Image(t, "nav-home", 20, "accent"); t.image:SetPoint("LEFT", 8, 0)
        t.name = ui:Text(t, "", 13, "text"); t.name:SetPoint("LEFT", 34, 0)
        t.always = ui:Text(t, L["always on"], 12, "muted", "RIGHT"); t.always:SetPoint("RIGHT", -10, 0)
        t.switch = ui:Switch(t, { onToggle = function(on)
            st.on[t.m.key] = on or nil
            st.sel, st.preset = t.m.key, nil
            Intro.Draw()
        end })
        t.switch:SetPoint("RIGHT", -10, 0)
        t:SetScript("OnEnter", function(s) ui:Paint(s.bg, "fill", "hover") end)
        t:SetScript("OnLeave", function() Intro.Draw() end)
        t:SetScript("OnClick", function() st.sel = t.m.key; Intro.Draw() end)
        p.tiles[i] = t
    end
    local s = CreateFrame("Frame", nil, p)
    p.strip = s
    s:SetSize(CW, 168)
    ui:Fill(s, "BACKGROUND", "panel"):SetAllPoints()
    ui:Border(s, "line")
    s.preview = preview(s, 310, 136); s.preview:SetPoint("LEFT", 16, 0)
    s.name = ui:Text(s, "", 18, "accent"); s.name:SetPoint("TOPLEFT", 346, -18)
    s.what = ui:Text(s, "", 13, "text"); s.what:SetPoint("TOPLEFT", 346, -48); s.what:SetWidth(CW - 346 - 20)
    s.where = ui:Text(s, "", 12, "muted"); s.where:SetPoint("BOTTOMLEFT", 346, 18); s.where:SetWidth(CW - 346 - 20)

    p = f.pages.options
    p.rows = {}
    for i, q in ipairs(QUESTIONS) do
        local r = CreateFrame("Frame", nil, p)
        r:SetSize(680, 66)
        ui:Fill(r, "BACKGROUND", "panel"):SetAllPoints()
        r.name = ui:Text(r, L[q.name], 15, "text"); r.name:SetPoint("TOPLEFT", 16, -13)
        r.text = ui:Text(r, L[q.text], 13, "muted"); r.text:SetPoint("TOPLEFT", 16, -37)
        r.b, r.q = {}, q
        for k = #q.choices, 1, -1 do
            local c = q.choices[k]
            local b = ui:Button(r, { text = L[c[2]], style = "chip", height = 28, onClick = function() st.answers[q.key] = c[1]; Intro.Draw() end })
            if k == #q.choices then b:SetPoint("RIGHT", -14, 0) else b:SetPoint("RIGHT", r.b[k + 1], "LEFT", -6, 0) end
            b.value = c[1]
            r.b[k] = b
        end
        p.rows[i] = r
    end

    p = f.pages.done
    p.lines = {}
    for i = 1, 6 do
        local r = { label = ui:Text(p, "", 14, "muted"), value = ui:Text(p, "", 14, "text") }
        r.label:SetWidth(220); r.value:SetWidth(400)
        p.lines[i] = r
    end
    p.note = CreateFrame("Frame", nil, p)
    ui:Border(p.note, "accent")
    p.note.text = ui:Text(p.note, "", 13, "text"); p.note.text:SetPoint("TOPLEFT", 14, -12); p.note.text:SetWidth(612)

    f.back = ui:Button(f, { text = L["Back"], height = 32, onClick = function() Intro.Move(-1) end })
    f.back:SetPoint("BOTTOMLEFT", 30, 18)

    f.next = ui:Button(f, { text = "", style = "pri", height = 32, onClick = function()
        if st.step == "done" then Intro.Finish(true) else Intro.Move(1) end
    end })
    f.next:SetPoint("BOTTOMRIGHT", -30, 18)
    f.finish = ui:Button(f, { text = "", height = 32, onClick = function() Intro.Finish() end })
    f.finish:SetPoint("RIGHT", f.next, "LEFT", -8, 0)
    f.skip = ui:Link(f, { text = L["Skip the introduction"], size = 13, onClick = function() Intro.Skip() end })
    f.skip:SetPoint("RIGHT", f.next, "LEFT", -16, 0)
    f.dots = {}
    for i = 1, 5 do
        local b = ui:Icon(f, { image = "diamond-empty", size = 24, onClick = function(s) if s.step then st.step = s.step; Intro.Draw() end end })
        f.dots[i] = b
    end
end

function Intro.Start(who)
    if V3.Main.frame then V3.Main.frame:Hide() end
    if V3.SettingsWindow and V3.SettingsWindow.frame then V3.SettingsWindow.frame:Hide() end
    st = { who = who, step = "welcome", sel = "core", on = {}, answers = {}, theme = S.Get("look.theme"), lang = S.Get("look.language") }

    if who == "new" then st.preset = "all" end
    for _, m in ipairs(installed()) do if who == "new" or Modules.On(m) then st.on[m.key] = true end end
    for _, q in ipairs(QUESTIONS) do st.answers[q.key] = q.get() end
    if not f then build() end
    if f:IsShown() then Intro.Draw() else f:Show() end
end

function Intro.Preset(key)
    for _, d in ipairs(PRESETS) do
        if d.key == key then
            st.preset, st.on = key, {}
            for _, k in ipairs(d.mods) do st.on[k] = true end
        end
    end
    Intro.Draw()
end

function Intro.Move(d)
    local i, l = index()
    if l[i + d] then st.step = l[i + d] end
    Intro.Draw()
end

function Intro.Skip()
    state().intro = "done"
    if st.who ~= "again" then V3.News.Seen() end
    if S.Get("look.theme") ~= st.theme then S.Set("look.theme", st.theme) end
    f:Hide()
    V3.Main:Open()
end

function Intro.Finish(tour)
    state().intro = "done"
    if st.who ~= "again" then V3.News.Seen() end
    if st.who ~= "update" then
        for _, q in ipairs(questions()) do q.set(st.answers[q.key]) end
    end
    local lang = language()
    if st.who ~= "update" then S.Set("look.language", st.lang) end
    for _, m in ipairs(installed()) do Modules.Set(m, st.on[m.key]) end
    f:Hide()
    local reload = Modules.Pending() > 0 or lang
    if tour and reload then state().tour = "due" end
    if tour and not reload then V3.Tour.Start() else V3.Main:Open() end

    if Modules.Pending() > 0 then V3.AskReload() end
    if lang then V3.AskReload(st.lang) end
end

function Intro.Due()
    local s = state().intro
    if s == "done" then return nil end
    return s == "update" and "update" or "new"
end

V3.WhenAwake(function()
    if _G.NBK_NO_INTRO then return end
    C_Timer.After(2, function()
        local who = Intro.Due()

        if V3.TakeoverUI.WillShow() then return end
        if who and not InCombatLockdown() then Intro.Start(who) end
    end)
end)

V3.WhenOpen(function() V3.AddCommand("intro", function() Intro.Start("again") end) end)

local TITLES = {
    welcome = function()
        if st.who == "update" then return "NBK 3.0 is here", "Everything is newly ordered. Your blacklist and your settings stay as they are." end
        return "Welcome to NBK", "Remember whom you don't want to play with again. Set up in a minute."
    end,
    use = function() return "What do you use NBK for?", "This picks fitting modules. In the next step you can change each one." end,
    modules = function()
        return st.who == "new" and "Which modules do you want?" or "Your modules", "Each can be switched on and off later under \"Modules\"."
    end,
    options = function() return "How should NBK behave?", "The most important settings. The rest has good defaults." end,
    done = function() return "All set", "The tour shows you in five stops where you find what." end,
}

local draw = {}

function draw.welcome(p)
    local new = st.who ~= "update"
    for _, x in ipairs({ p.langL, p.lang, p.themeL, p.theme, p.langNote }) do x:SetShown(new) end
    for _, r in ipairs(p.news) do r:SetShown(not new) end
    p.all:SetShown(not new)
    p.lang:Set(st.lang); p.theme:Set(S.Get("look.theme"))
    p.langNote:SetShown(new and language())
    p.core:SetShown(#installed() == 0)
end

function draw.use(p)
    for _, b in ipairs(p.rows) do b:Look() end
end

function draw.modules(p)
    local L, all = V3.L, installed()
    table.insert(all, 1, CORE)
    local found
    for _, m in ipairs(all) do if m.key == st.sel then found = m end end
    if not found then found, st.sel = CORE, "core" end
    local w = (CW - 30) / 4
    for i, t in ipairs(p.tiles) do
        local m = all[i]
        t:SetShown(m ~= nil)
        if m then
            local core = m == CORE
            local on = core or st.on[m.key] and true or false
            t.m = m
            t:ClearAllPoints(); t:SetPoint("TOPLEFT", ((i - 1) % 4) * (w + 10), -math.floor((i - 1) / 4) * 72)
            t.image:SetTexture(ui:File(m.icon))
            t.name:SetText(L[m.name]); t.name:SetWidth(w - 34 - (core and 74 or 54))
            t.always:SetShown(core); t.switch:SetShown(not core); t.switch:Set(on)
            t.border(on and "accent" or "line")
            ui:Paint(t.bg, "fill", m == found and "hover" or "panel")
        end
    end
    local s, a = p.strip, ABOUT[found.key] or ABOUT.core
    s:ClearAllPoints(); s:SetPoint("TOPLEFT", 0, -math.ceil(#all / 4) * 72 - 4)
    s.preview:Set(a)
    s.name:SetText(L[found.name])
    s.what:SetText(L[a.what])
    s.where:SetText(L["Where: %s"]:format(L[a.where]))
end

function draw.options(p)
    local y = 10
    for _, r in ipairs(p.rows) do
        local on = not r.q.shown or r.q.shown()
        r:SetShown(on)
        if on then
            r:ClearAllPoints(); r:SetPoint("TOP", 0, -y); y = y + 78
            for _, b in ipairs(r.b) do b:Select(st.answers[r.q.key] == b.value) end
        end
    end
end

function draw.done(p)
    local L, lines, names = V3.L, {}, {}
    for _, m in ipairs(installed()) do if st.on[m.key] then names[#names + 1] = L[m.name] end end
    if #installed() > 0 then lines[#lines + 1] = { L["Modules"], #names > 0 and table.concat(names, ", ") or L["None, just the blacklist"] } end
    if st.who == "update" then
        lines[#lines + 1] = { L["Your data"], L["Blacklist and settings unchanged"] }
    else
        for _, q in ipairs(questions()) do
            for _, c in ipairs(q.choices) do if c[1] == st.answers[q.key] then lines[#lines + 1] = { L[q.name], L[c[2]] } end end
        end
    end
    local y = 10
    for i, r in ipairs(p.lines) do
        local d = lines[i]
        r.label:SetShown(d ~= nil); r.value:SetShown(d ~= nil)
        if d then
            r.label:SetText(d[1]); r.value:SetText(d[2])
            r.label:ClearAllPoints(); r.label:SetPoint("TOPLEFT", 60, -y)
            r.value:ClearAllPoints(); r.value:SetPoint("TOPLEFT", 290, -y)
            y = y + math.max(math.ceil(ui:TextHeight(r.label)), math.ceil(ui:TextHeight(r.value))) + 12
        end
    end
    local on, off = changes()
    local text = {}
    if #on > 0 then text[#text + 1] = L["Switched on: %s."]:format(table.concat(on, ", ")) end
    if #off > 0 then text[#text + 1] = L["Switched off: %s."]:format(table.concat(off, ", ")) end
    if language() then text[#text + 1] = L["Language: %s."]:format(V3.Locale.Name(V3.Locale.Resolve(st.lang))) end
    p.note:SetShown(#text > 0)
    if #text > 0 then
        text[#text + 1] = L["For that the interface reloads once. Your data stays."]
        p.note.text:SetText(table.concat(text, "\n"))
        p.note:SetSize(640, math.ceil(ui:TextHeight(p.note.text)) + 24)
        p.note:ClearAllPoints(); p.note:SetPoint("TOP", 0, -y - 12)
    end
end

local NAMES = { welcome = "Welcome", use = "What for?", modules = "Modules", options = "Options", done = "Done" }

function Intro.Draw()
    if not f or not f:IsShown() then return end
    local L = V3.L
    local i, l = index()
    local h, t = TITLES[st.step]()
    f.head:SetText(L[h]); f.sub:SetText(L[t])
    for key, p in pairs(f.pages) do p:SetShown(key == st.step) end
    draw[st.step](f.pages[st.step])
    local last = st.step == "done"
    f.back:SetShown(i > 1)
    f.skip:SetShown(not last)
    f.finish:SetShown(last)
    if last then f.finish:Label(reloads() and L["Reload and finish"] or L["Finish"]) end
    f.next:Label(last and (reloads() and L["Reload and start the tour"] or L["Start the tour"]) or i == 1 and L["Let's go"] or L["Next"])
    for k, b in ipairs(f.dots) do
        b.step = l[k]
        b:SetShown(b.step ~= nil)
        if b.step then
            b.tip = L[NAMES[b.step]]
            b:ClearAllPoints(); b:SetPoint("BOTTOM", f, "BOTTOM", (k - (#l + 1) / 2) * 28 - 80, 22)
            b:Set(k <= i and "diamond" or "diamond-empty")
            b.keys.image = k < i and "line" or "accent"
            b:Look()
        end
    end
end
