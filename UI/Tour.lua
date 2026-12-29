local _, V3 = ...
local ui, S, Main, Blacklist = V3.UI, V3.Settings, V3.Main, V3.Blacklist

local Tour = {}
V3.Tour = Tour

local STOPS = { "icon", "menu", "warn", "main", "card" }
Tour.STOPS = STOPS

local BOX_W, PAD, ROW = 360, 18, 20
local GOLD, WHITE, GREY = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.6, 0.6, 0.6 }
local f, at
local visit = 0

local function state() return V3.db.state end
local function stop() return at and STOPS[at] end

local NAME = "Morthak"
local function realm() return V3.flavor ~= "forever" and GetNormalizedRealmName and GetNormalizedRealmName() or nil end

local function sample()
    local now = time()
    return { name = NAME, realm = realm(), class = "WARRIOR", reason = "Quitter",
        notes = V3.L["An example for the tour. Nothing of it is saved."],
        addedAt = now - 3 * 86400, lastSeen = now - 3600, encounterCount = 2, mute = true }
end

local function menuPlayer() return { key = Blacklist.SAMPLE .. "-menu", name = NAME, realm = realm(), class = "WARRIOR" } end

local function gameText(parent, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local now = V3.Locale.Current()
    local other = now ~= V3.Locale.Client() and (now == "ruRU" or V3.Locale.Font(now) ~= nil)
    fs:SetFont(not other and STANDARD_TEXT_FONT or ui.font, size, "")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs.fontSize = size
    return fs
end

local function buildMenu()
    local m
    if TooltipBackdropTemplateMixin then
        local ok, made = pcall(CreateFrame, "Frame", nil, f, "TooltipBackdropTemplate")
        if ok then m = made end
    end
    if not m then
        m = CreateFrame("Frame", nil, f)
        local bg = m:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.05, 0.05, 0.05, 0.94)
        local function edge(a, b)
            local e = m:CreateTexture(nil, "BORDER")
            e:SetColorTexture(0.4, 0.4, 0.4, 1)
            e:SetPoint(a); e:SetPoint(b)
            return e
        end
        edge("TOPLEFT", "TOPRIGHT"):SetHeight(1); edge("BOTTOMLEFT", "BOTTOMRIGHT"):SetHeight(1)
        edge("TOPLEFT", "BOTTOMLEFT"):SetWidth(1); edge("TOPRIGHT", "BOTTOMRIGHT"):SetWidth(1)
    end
    m:SetFrameStrata("DIALOG")
    m:SetPoint("CENTER", UIParent, "CENTER", -260, 60)
    m.rows = {}
    function m:Row(i)
        local r = self.rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, self)
        r:SetHeight(ROW)
        r.text = gameText(r, 12); r.text:SetPoint("LEFT", 0, 0)
        r.arrow = r:CreateTexture(nil, "ARTWORK")
        r.arrow:SetTexture(ui:File("down")); r.arrow:SetSize(10, 10); r.arrow:SetPoint("RIGHT", 0, 0)
        r.arrow:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
        r.arrow:SetVertexColor(GREY[1], GREY[2], GREY[3], 1)
        r.line = r:CreateTexture(nil, "ARTWORK"); r.line:SetHeight(1)
        r.line:SetPoint("LEFT"); r.line:SetPoint("RIGHT"); r.line:SetColorTexture(0.35, 0.35, 0.35, 1)
        self.rows[i] = r
        return r
    end
    return m
end

local function buildBox()
    local L = V3.L
    local b = CreateFrame("Frame", "NBKTourBox", f)
    b:SetFrameStrata("FULLSCREEN_DIALOG")
    b:SetFrameLevel(100)
    b:SetClampedToScreen(true)
    b:EnableMouse(true)
    b:SetWidth(BOX_W)
    ui:Panel(b)
    b.title = ui:Text(b, "", 17, "accent"); b.title:SetPoint("TOPLEFT", PAD, -16); b.title:SetWidth(BOX_W - PAD * 2 - 30)
    b.close = ui:Icon(b, { image = "close", size = 24, tip = L["End the tour"], onClick = function() Tour.Stop() end })
    b.close:SetPoint("TOPRIGHT", -10, -12)
    b.text = ui:Text(b, "", 13, "text"); b.text:SetPoint("TOPLEFT", PAD, -48); b.text:SetWidth(BOX_W - PAD * 2)
    b.text:SetWordWrap(true)
    b.count = ui:Text(b, "", 12, "muted"); b.count:SetPoint("BOTTOMLEFT", PAD, 22)
    b.next = ui:Button(b, { text = "", style = "pri", onClick = function() Tour.Next() end })
    b.next:SetPoint("BOTTOMRIGHT", -14, 14)
    b.back = ui:Button(b, { text = L["Back"], onClick = function() Tour.Go(at - 1) end })
    b.back:SetPoint("RIGHT", b.next, "LEFT", -8, 0)
    return b
end

local function ring(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetFrameStrata("DIALOG")
    r:SetFrameLevel(90)
    for _, p in ipairs({ 0, 1 }) do
        local e = CreateFrame("Frame", nil, r)
        e:SetPoint("TOPLEFT", p, -p); e:SetPoint("BOTTOMRIGHT", -p, p)
        ui:Border(e, "accent")
    end
    r:Hide()
    return r
end

local function build()
    f = CreateFrame("Frame", "NBKTour", UIParent)
    Tour.frame = f
    f:SetAllPoints(UIParent)
    f:SetFrameStrata("DIALOG")
    f:Hide()
    tinsert(UISpecialFrames, "NBKTour")
    f:SetScript("OnHide", function() if at then Tour.Stop() end end)

    f.shade = CreateFrame("Frame", nil, f)
    f.shade:SetFrameStrata("BACKGROUND")
    f.shade:SetAllPoints(UIParent)
    local shade = f.shade:CreateTexture(nil, "BACKGROUND"); shade:SetAllPoints(); shade:SetColorTexture(0, 0, 0, 0.45)
    f.rings = { ring(f), ring(f) }
    f.menu = buildMenu()
    f.box = buildBox()
    ui:OnDraw(function() if at then Tour.Draw() end end)
end

local function lock(on)
    local card = V3.Card.frame
    if not card then return end
    if not f.lock then
        f.lock = CreateFrame("Frame", nil, card)
        f.lock:EnableMouse(true)
        f.lock:Hide()
    end
    if on then
        f.lock:SetParent(card)
        f.lock:SetAllPoints(card)
        f.lock:SetFrameLevel(card:GetFrameLevel() + 100)
    end
    f.lock:SetShown(on)
end

local function warning() return ui.confirms and ui.confirms.tour end

local function leave()
    f.menu:Hide()
    local w = warning()
    if w and w:IsShown() then w:Hide() end
    lock(false)
    Blacklist.SetSample(nil)
    if Main.selected == Blacklist.SAMPLE then V3.Card:Close() end
end

local enter = {}

function enter.warn()
    local title, text, yes, no = V3.WarningText({ sample() })
    local mine = visit

    local function on() C_Timer.After(0, function() if at and visit == mine then Tour.Next() end end) end
    ui:Confirm({ id = "tour", title = title, text = text, yes = yes, no = no, enter = false, onYes = on, onNo = on })
end

function enter.main() Main:Open("home") end

function enter.card()
    Main:Open("home")
    local e = sample()
    Blacklist.SetSample(e)
    Main:Select(Blacklist.SAMPLE, e)
    lock(true)
end

local function around(r, target, gap)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", target, "TOPLEFT", -gap, gap)
    r:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", gap, -gap)
    r:Show()
end

local function icon()
    local b = V3.Launcher.Button()
    if b and b:IsVisible() then return b, "icon" end
    local c = AddonCompartmentFrame
    if c and c.IsVisible and c:IsVisible() then return c, "compartment" end
    return nil, "none"
end

local function drawMenu(m)
    local L = V3.L
    local items = {
        { text = NAME, color = GOLD },
        { text = _G.WHISPER or L["Whisper"] },
        { text = _G.INVITE or L["Invite"] },
        { divider = true },
        { text = "|cff9b59b6NBK|r" },
    }
    local own = V3.Menus.Lines(menuPlayer())
    for _, it in ipairs(own) do items[#items + 1] = it end
    local w, y = 150, 10
    for i, it in ipairs(items) do
        local r = m:Row(i)
        r.text:SetShown(not it.divider); r.line:SetShown(it.divider == true); r.arrow:SetShown(it.sub == true)
        local h = it.divider and 9 or ROW
        if not it.divider then
            r.text:SetText(it.text)
            local c = it.color or WHITE
            r.text:SetTextColor(c[1], c[2], c[3], 1)
            w = math.max(w, ui:TextWidth(r.text) + (it.sub and 26 or 0))
        end
        r:SetHeight(h)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 14, -y); r:SetPoint("TOPRIGHT", -12, -y)
        r:Show()
        y = y + h
    end
    for i = #items + 1, #m.rows do m.rows[i]:Hide() end
    m:SetSize(math.ceil(w) + 26, y + 10)
    m:Show()
    return own
end

local TEXT = {}

function TEXT.icon(b)
    local L = V3.L
    local target, kind = icon()
    if kind == "icon" then
        around(f.rings[1], target, 6)
        b:SetPoint("TOPRIGHT", target, "BOTTOMLEFT", -16, -10)
        return L["Minimap icon"], L["Your way into NBK. Left-click opens and closes the window, right-click a small menu, Shift+right-click the settings. You can drag it around the minimap."]
    end
    if kind == "compartment" then
        around(f.rings[1], target, 4)
        b:SetPoint("TOPRIGHT", target, "BOTTOMLEFT", -16, -10)
    else
        b:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -240, -60)
    end
    return L["Minimap icon"], (kind == "compartment" and L["The icon at the minimap is switched off. Here in the game's addon menu NBK is always there, and /nbk opens it, too."]
        or L["The icon at the minimap is switched off. /nbk opens NBK."]) .. " " .. L["You can switch the icon on in the settings under \"Look\"."]
end

function TEXT.menu(b)
    local L = V3.L
    local title = L["Right-click on a player"]
    if not V3.Menus.Available() then
        b:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
        return title, L["On this client NBK cannot add to the game's menus. Add players with \"Add player\" in the main window."]
    end
    local own = drawMenu(f.menu)
    around(f.rings[1], f.menu, 6)
    b:SetPoint("TOPLEFT", f.menu, "TOPRIGHT", 24, 0)
    local text = L["In the world, in your group or in the chat: NBK has its part in the menu of every player. Add the player with or without a reason."]

    for _, it in ipairs(own) do
        if it.order == 20 then text = text .. " " .. L["With \"Remember\" also as a good player."]; break end
    end
    return title, text
end

function TEXT.warn(b)
    local L = V3.L
    local w = warning()
    if w and w:IsShown() then
        around(f.rings[1], w, 6)
        b:SetPoint("TOP", w, "BOTTOM", 0, -24)
    else
        b:SetPoint("CENTER", UIParent, "CENTER", 0, -120)
    end
    local text
    if not S.Get("warn.group") then
        text = L["Warnings are switched off. This is how they would look. You can switch them on in the settings under \"Warnings\"."]
    elseif not S.Get("warn.popup") then
        text = L["NBK tells you in the chat when someone from your blacklist is in your group; this window is switched off. You can switch it on in the settings under \"Warnings\"."]
    else
        text = L["This is how NBK tells you that someone from your blacklist is in your group. Sound and chat line are set under \"Warnings\"."]
    end
    return L["Warning"], text
end

function TEXT.main(b)
    local L = V3.L
    local mf = Main.frame
    if not (mf and mf:IsShown()) then
        b:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    else
        local top = S.Get("look.nav") == "top"
        around(f.rings[1], mf.nav, 2)
        around(f.rings[2], mf.cog, 2)
        if top then b:SetPoint("TOP", mf.nav, "BOTTOM", 0, -24) else b:SetPoint("TOPLEFT", mf.nav, "TOPRIGHT", 24, -10) end
    end
    local where = S.Get("look.nav") == "top" and L["All your lists in one place: each page has its tab at the top, only those of your modules."]
        or L["All your lists in one place: each page is in the sidebar, only those of your modules."]
    return L["Main window"], where .. " " .. L["The cog opens the settings. Under \"Start\" you find this tour and the introduction again."]
end

function TEXT.card(b)
    local L = V3.L
    local card = V3.Card.frame
    if card and card:IsVisible() then

        local own = S.Get("look.card") == "own" and V3.Card.window
        around(f.rings[1], own or card, own and 6 or 2)
        b:SetPoint("TOPRIGHT", own or card, "TOPLEFT", -24, -10)
    else
        b:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    return L["Player card"], L["Everything about one player: reason, notes, and every list the player is on. A click on a name in any list opens the card. %s is only an example and is not saved."]:format(NAME)
end

function Tour.Draw()
    if not at or not f:IsShown() then return end
    local L, b = V3.L, f.box
    f:SetScale(ui.scale)
    for _, r in ipairs(f.rings) do r:Hide() end
    b:ClearAllPoints()
    local title, text = TEXT[stop()](b)
    b.title:SetText(title)
    b.text:SetText(text)
    b.count:SetText(L["%d of %d"]:format(at, #STOPS))
    b.back:SetShown(at > 1)
    b.next:Label(at == #STOPS and L["Finish"] or L["Next"])
    b:SetHeight(48 + math.ceil(ui:TextHeight(b.text)) + 66)
end

function Tour.Go(i)
    if not STOPS[i] then return end
    leave()
    at, visit = i, visit + 1
    if enter[stop()] then enter[stop()]() end
    Tour.Draw()
end

function Tour.Next()
    if not at then return end
    if at >= #STOPS then
        Tour.Stop()
        Main:Open("home")
    else
        Tour.Go(at + 1)
    end
end

function Tour.Start()
    if InCombatLockdown() then V3.Print(V3.L["The tour cannot start in combat."]); return end
    state().tour = nil
    if not f then build() end
    for _, w in ipairs({ Main.frame, V3.SettingsWindow and V3.SettingsWindow.frame, V3.Intro and V3.Intro.frame }) do
        if w and w:IsShown() then w:Hide() end
    end
    ui:Sharpen()
    f:Show()
    Tour.Go(1)
end

function Tour.Stop()
    if not f then return end
    local was = at
    at = nil
    if was then leave() end
    for _, r in ipairs(f.rings) do r:Hide() end
    f:Hide()
end

function Tour.Running() return at ~= nil end

V3.OnGame("PLAYER_REGEN_DISABLED", function() if at then Tour.Stop() end end)

V3.WhenAwake(function()
    if _G.NBK_NO_INTRO then return end
    C_Timer.After(2, function()
        if state().tour == "due" and not InCombatLockdown() and not V3.Intro.Due() then Tour.Start() end
    end)
end)

V3.WhenOpen(function() V3.AddCommand("tour", function() Tour.Start() end) end)
