local _, V3 = ...
local ui = V3.UI

local Seasonal = {}
V3.Seasonal = Seasonal

local TEX = "Interface\\AddOns\\" .. V3.name .. "\\Media\\Seasonal\\"

local BEVEL = LibStub("NerzorsUILib-2.0").BEVEL or 22
local BUTTON = { h = 12, lift = 8, inset = 0, capOut = 2, stripIn = 6, sublevel = 6 }
local WINDOW = { h = 20, lift = 14, inset = BEVEL, capOut = 3, stripIn = 10, sublevel = 5 }

Seasonal.force = nil

function Seasonal.December()
    local t = date("*t")
    return type(t) == "table" and t.month == 12
end

function Seasonal.Active()
    return V3.Settings.Get("look.seasonal") and (Seasonal.force or Seasonal.December()) and true or false
end

local function main() return V3.Main and V3.Main.frame end

local function inMain(frame)
    local root = main()
    local p = root and frame:GetParent()
    while p do
        if p == root then return true end
        p = p:GetParent()
    end
    return false
end

local function build(host, edge, d)
    local strip, cap = d.inset + d.stripIn, d.inset - d.capOut
    local mid = host:CreateTexture(nil, "OVERLAY", nil, d.sublevel)
    mid:SetTexture(TEX .. "snow-cap.png", "REPEAT", "CLAMP")
    mid:SetPoint("TOPLEFT", edge, "TOPLEFT", strip, d.lift)
    mid:SetPoint("TOPRIGHT", edge, "TOPRIGHT", -strip, d.lift)
    mid:SetHeight(d.h)

    local left = host:CreateTexture(nil, "OVERLAY", nil, d.sublevel + 1)
    left:SetTexture(TEX .. "snow-cap-end.png")
    left:SetSize(d.h, d.h)
    left:SetPoint("TOPLEFT", edge, "TOPLEFT", cap, d.lift)

    local right = host:CreateTexture(nil, "OVERLAY", nil, d.sublevel + 1)
    right:SetTexture(TEX .. "snow-cap-end.png")
    right:SetTexCoord(1, 0, 0, 1)
    right:SetSize(d.h, d.h)
    right:SetPoint("TOPRIGHT", edge, "TOPRIGHT", -cap, d.lift)

    local tile, offset = d.h * 512 / 32, math.random()
    local function fit()
        local w = math.max(0, edge:GetWidth() - 2 * strip)
        mid:SetTexCoord(offset, offset + w / tile, 0, 1)
    end
    edge:HookScript("OnSizeChanged", fit)
    fit()
    return { mid, left, right }
end

local function show(list, on)
    for _, t in ipairs(list or {}) do t:SetShown(on) end
end

local hooked = false
local function window()
    local f = main()
    if not f then return end
    if not hooked then
        hooked = true
        f:HookScript("OnShow", function() Seasonal.Refresh() end)
    end
    local on = Seasonal.Active()
    if on and not f.snow then f.snow = build(f.drag, f, WINDOW) end
    show(f.snow, on)
end

local function button(b)
    local inside = inMain(b)
    if inside and not hooked then window() end
    local on = inside and Seasonal.Active()
    if on and not b.snow then b.snow = build(b, b, BUTTON) end
    show(b.snow, on)
end

function Seasonal.Refresh()
    window()
    ui:ApplyButtonDecor()
end

ui:SetButtonDecor(button)
V3.On("SETTING_CHANGED", function(id) if id == "look.seasonal" then Seasonal.Refresh() end end)
