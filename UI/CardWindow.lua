local _, V3 = ...
local ui, Main, Card = V3.UI, V3.Main, V3.Card

local WIDTH, GAP = 310, 10
local SNAP = 40
local w

local function snap() return V3.Settings.Get("look.cardSnap") end

local function dropped()
    local f = Main.frame
    local left, right, top, bottom = w:GetLeft(), w:GetRight(), w:GetTop(), w:GetBottom()
    if not left or not f:GetLeft() or top < f:GetBottom() or bottom > f:GetTop() then return nil end
    if math.abs(left - f:GetRight()) <= SNAP then return "right" end
    if math.abs(right - f:GetLeft()) <= SNAP then return "left" end
end

local function side()
    local f, want = Main.frame, snap()
    local need, screen = WIDTH + GAP, UIParent:GetWidth() / ui.scale
    local left, right = f:GetLeft() or 0, f:GetRight() or 0
    if want == "left" then return left < need and right + need <= screen and "right" or "left" end
    return right + need > screen and left >= need and "left" or "right"
end

local function anchor()
    local free = snap() == "free" and ui.places().card ~= nil
    w.dock:SetShown(free)
    local at = free and "free" or side()
    if w.at == at then return end
    w.at = at
    if free then
        w:Place()
    else
        w:ClearAllPoints()
        if at == "left" then w:SetPoint("TOPRIGHT", Main.frame, "TOPLEFT", -GAP, 0) else w:SetPoint("TOPLEFT", Main.frame, "TOPRIGHT", GAP, 0) end
    end
    ui:Align(w)
end

local function build()
    local L = V3.L
    w = ui:Window({ name = "Card", title = L["Player"], width = WIDTH, height = 580, key = "card",
        draw = function() Card:Draw() end,
        onDrop = function()
            w.at = nil
            local at = dropped()
            if not at then w:SavePlace() end
            V3.Settings.Set("look.cardSnap", at or "free")
            anchor()
            return true
        end })
    w.close:SetScript("OnClick", function() ui:HideTip(); Card:Close() end)
    w.dock = ui:Icon(w.drag, { image = "side-collapse", size = 26, tip = L["Dock to the main window"], onClick = function() V3.Settings.Set("look.cardSnap", "right"); anchor() end })
    w.dock:SetPoint("RIGHT", w.close, "LEFT", -2, 0)
    w.host = CreateFrame("Frame", nil, w)
    w.host:SetPoint("TOPLEFT", 8, -48); w.host:SetPoint("BOTTOMRIGHT", -8, 24)
    Card.window = w
end

function Card:Place()
    local own = V3.Settings.Get("look.card") == "own"
    if w and not (own and self:IsOpen()) then w:Hide() end
    if not self:IsOpen() then return end
    if own and not w then build() end
    self:Attach(own and w.host or Main.frame.dock)
    if own then
        w:SetHeight(Main.frame:GetHeight())
        anchor()
        if not w:IsShown() then w:Show() end
    end
    self:Draw()
end

function Card:Moved() if w and w:IsShown() then anchor() end end
function Card:Hidden() if w then w:Hide() end end

V3.On("SETTING_CHANGED", function(id)
    if w and id == "look.scale" then w.at = nil end
end)
