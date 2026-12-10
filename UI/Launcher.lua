local _, V3 = ...
local ui, Main, Names, Classes, Reasons, Blacklist, Group = V3.UI, V3.Main, V3.Names, V3.Classes, V3.Reasons, V3.Blacklist, V3.Group

local Launcher = {}
V3.Launcher = Launcher

local TITLE, LOGO = "Nerzors Blacklist Keeper", V3.LOGO
local MAX = 5

local extra = {}
function Launcher.AddMenu(fn) extra[#extra + 1] = fn end

local function menu()
    local L, items = V3.L, {}
    items[1] = { text = L["Add player"], onClick = function() V3.AddPlayer({}) end }
    for _, fn in ipairs(extra) do
        local ok, item = pcall(fn)
        if not ok then V3.Error(item) elseif item then items[#items + 1] = item end
    end
    items[#items + 1] = { separator = true }
    for _, p in ipairs(Main.Pages()) do items[#items + 1] = { text = p.name, onClick = function() Main:Open(p.key) end } end
    items[#items + 1] = { separator = true }
    items[#items + 1] = { text = L["Settings"], onClick = function() V3.OpenSettings() end }
    ui:Menu(nil, items)
end

function Launcher.Click(mouse)
    if mouse ~= "RightButton" then
        Main:Toggle()
    elseif IsShiftKeyDown() then
        V3.OpenSettings()
    else
        menu()
    end
end

function Launcher.Tooltip(tt, hint)
    local L = V3.L
    tt:AddLine(TITLE, 0.61, 0.35, 0.71)
    tt:AddLine(L["Blacklist"] .. ": " .. Blacklist.Count(), 1, 1, 1)
    local listed = {}
    for _, m in ipairs(Group.Members()) do listed[#listed + 1] = Blacklist.Find(m.key) end
    if #listed > 0 then
        tt:AddLine(" ")
        tt:AddLine(L["In your group"], 1, 0.4, 0.4)
        for i = 1, math.min(MAX, #listed) do
            local e = listed[i]
            local reason = e.reason and e.reason ~= "" and Reasons.Text(e.reason) or L["no reason logged"]
            tt:AddLine(Names.Display(e.name, e.realm, Classes.Hex(e.class)) .. " - " .. reason, 1, 0.4, 0.4)
        end
        if #listed > MAX then tt:AddLine(L["and %d more"]:format(#listed - MAX), 1, 0.4, 0.4) end
    end
    tt:AddLine(" ")
    tt:AddLine(L["Left-click: open and close"], 0.7, 0.7, 0.7)
    tt:AddLine(L["Right-click: menu"], 0.7, 0.7, 0.7)
    tt:AddLine(L["Shift+right-click: settings"], 0.7, 0.7, 0.7)
    if hint then tt:AddLine(hint, 0.7, 0.7, 0.7) end
end

local function showTip(owner, anchor, hint)
    GameTooltip:SetOwner(owner, anchor)
    Launcher.Tooltip(GameTooltip, hint)
    GameTooltip:Show()
end
local function hideTip() GameTooltip:Hide() end

local SIZE, EDGE, ANGLE = 32, 5, 225
local atan2 = math.atan2 or math.atan
local button

local function angle()
    local a = V3.db.state.minimap
    return type(a) == "number" and a == a and a or ANGLE
end

local function place()
    local a = math.rad(angle())
    local x, y = math.cos(a), math.sin(a)
    local w, h = Minimap:GetWidth() / 2 + EDGE, Minimap:GetHeight() / 2 + EDGE
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        local k = 1 / math.max(math.abs(x), math.abs(y))
        x, y = x * k, y * k
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
end

local function drag()
    local mx, my = Minimap:GetCenter()
    if not mx then return end
    local k = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    V3.db.state.minimap = math.deg(atan2(cy / k - my, cx / k - mx)) % 360
    place()
end

local function build()
    local b = CreateFrame("Button", "NBKMinimapButton", Minimap)
    b:SetSize(SIZE, SIZE)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b.logo = b:CreateTexture(nil, "ARTWORK")
    b.logo:SetPoint("CENTER")
    b.logo:SetTexture(LOGO)
    local function look(over) b.logo:SetSize(over and SIZE - 4 or SIZE - 8, over and SIZE - 4 or SIZE - 8) end
    look(false)
    b:SetScript("OnClick", function(_, mouse) hideTip(); Launcher.Click(mouse) end)
    b:SetScript("OnEnter", function(s) look(true); showTip(s, "ANCHOR_LEFT", V3.L["Drag: move around the minimap"]) end)
    b:SetScript("OnLeave", function() look(false); hideTip() end)
    b:SetScript("OnDragStart", function(s) hideTip(); s:SetScript("OnUpdate", drag) end)
    b:SetScript("OnDragStop", function(s) s:SetScript("OnUpdate", nil) end)
    button = b
end

function Launcher.Button() return button end

local function refresh()
    if not Minimap then return end
    local on = V3.Settings.Get("look.minimap")
    if not button then
        if not on then return end
        build()
    end
    place()
    button:SetShown(on)
end

local function broker()
    local LDB = LibStub:GetLibrary("LibDataBroker-1.1", true)
    if not LDB then return end
    LDB:NewDataObject(V3.name, {
        type = "launcher", label = TITLE, text = V3.L["Blacklist"], icon = LOGO,
        OnClick = function(_, mouse) Launcher.Click(mouse) end,
        OnTooltipShow = function(tt) Launcher.Tooltip(tt) end,
    })
end

local function compartment()
    local C = AddonCompartmentFrame
    if not C or not C.RegisterAddon then return end
    C:RegisterAddon({
        text = TITLE, icon = LOGO, notCheckable = true, registerForAnyClick = true,

        func = function(_, input)
            local mouse = type(input) == "table" and input.buttonName or "LeftButton"
            C_Timer.After(0, function() Launcher.Click(mouse) end)
        end,
        funcOnEnter = function(owner) showTip(owner, "ANCHOR_LEFT") end,
        funcOnLeave = hideTip,
    })
end

local function gameOptions()
    local L = V3.L
    local p = CreateFrame("Frame")
    p.name = TITLE
    local logo = p:CreateTexture(nil, "ARTWORK")
    logo:SetSize(64, 64); logo:SetPoint("TOPLEFT", 16, -16); logo:SetTexture(LOGO)
    local title = ui:Text(p, TITLE, 20, "accent"); title:SetPoint("TOPLEFT", 96, -22)
    local text = ui:Text(p, L["NBK has its own windows. Everything is set there."], 13, "text")
    text:SetPoint("TOPLEFT", 96, -52); text:SetWidth(460)
    local function go(fn)
        return function()
            for _, name in ipairs({ "SettingsPanel", "InterfaceOptionsFrame", "GameMenuFrame" }) do
                local w = _G[name]
                if w and w:IsShown() then HideUIPanel(w) end
            end
            fn()
        end
    end
    p.settings = ui:Button(p, { text = L["Open settings"], style = "pri", onClick = go(function() V3.OpenSettings() end) })
    p.settings:SetPoint("TOPLEFT", 96, -92)
    p.main = ui:Button(p, { text = L["Open the main window"], onClick = go(function() Main:Open() end) })
    p.main:SetPoint("LEFT", p.settings, "RIGHT", 8, 0)
    Launcher.options = p
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(p, TITLE)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(p)
    end
end

V3.WhenAwake(function()
    refresh()
    broker()
    compartment()
    gameOptions()
end)
V3.On("SETTING_CHANGED", function(id) if id == "look.minimap" and V3.ready and not V3.asleep then refresh() end end)
