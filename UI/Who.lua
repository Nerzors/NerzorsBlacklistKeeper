local _, V3 = ...
local Guilds = V3.Guilds

local Who = {}
V3.Who = Who

local RED = { 1, 0.25, 0.25 }

local function info(index)
    local F = C_FriendList
    if type(index) ~= "number" or not F or not F.GetWhoInfo then return nil end
    local ok, i = pcall(F.GetWhoInfo, index)
    return ok and type(i) == "table" and i or nil
end

local function nameText(button)
    if button.Name then return button.Name end
    local n = button.GetName and button:GetName()
    return n and _G[n .. "Name"] or nil
end

local function mark(button, on)
    local text = nameText(button)
    if on then
        if not button.nbkWho then
            button.nbkWho = button:CreateTexture(nil, "BACKGROUND", nil, -1)
            button.nbkWho:SetAllPoints(button)
            button.nbkWho:SetColorTexture(1, 0, 0, 0.22)
        end
        button.nbkWho:Show()
        if text and text.GetTextColor and not button.nbkColor then button.nbkColor = { text:GetTextColor() } end
        if text and text.SetTextColor then text:SetTextColor(RED[1], RED[2], RED[3]) end
    else
        if button.nbkWho then button.nbkWho:Hide() end
        local c = button.nbkColor
        if c and text and text.SetTextColor then text:SetTextColor(c[1], c[2], c[3], c[4]) end
        button.nbkColor = nil
    end
end

function Who.Look(button, index)
    if not button then return false end
    local listed = false
    if V3.Settings.Get("guilds.who") then
        local i = info(index)
        listed = i ~= nil and Guilds.ForWho(i.fullGuildName) ~= nil
    end
    local ok = pcall(mark, button, listed)
    return ok and listed
end

function Who.Update()
    if not WhoFrame or not WhoFrame:IsShown() then return end
    local box = WhoFrame.ScrollBox
    if box and box.ForEachFrame then
        box:ForEachFrame(function(button, data)
            local index = type(data) == "number" and data or type(data) == "table" and data.index or button.index
            Who.Look(button, index)
        end)
    elseif WhoListScrollFrame and FauxScrollFrame_GetOffset then
        local offset = FauxScrollFrame_GetOffset(WhoListScrollFrame) or 0
        for i = 1, WHOS_TO_DISPLAY or 17 do
            local button = _G["WhoFrameButton" .. i]
            if button and button:IsShown() then Who.Look(button, offset + i) end
        end
    end
end

local hooked = false
function Who.Hook()
    if hooked or not WhoFrame then return end
    hooked = true
    local function update() local ok, err = pcall(Who.Update); if not ok then V3.Error(err) end end
    if type(WhoList_Update) == "function" then hooksecurefunc("WhoList_Update", update) end
    local box = WhoFrame.ScrollBox
    if box and box.Update then hooksecurefunc(box, "Update", update) end
    WhoFrame:HookScript("OnShow", update)
end

V3.WhenAwake(function() pcall(Who.Hook) end)
V3.On("GUILDS_CHANGED", function() pcall(Who.Update) end)
V3.On("SETTING_CHANGED", function(id) if id == "guilds.who" then pcall(Who.Update) end end)
