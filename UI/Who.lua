local _, V3 = ...
local Guilds, Names, Blacklist = V3.Guilds, V3.Names, V3.Blacklist

local Who = {}
V3.Who = Who

local RED, GREEN = { 1, 0.25, 0.25 }, { 0.4, 0.85, 0.45 }
local BAR = { red = { 1, 0, 0, 0.22 }, green = { 0, 1, 0, 0.14 } }
local EUI, FOREVER_WINDOW = "EllesmereUIGroupFinder", "Blizzard_GroupFinder_VanillaStyle"
local secret = Names.IsSecret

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

local function mark(button, text, kind)
    if kind then
        if not button.nbkWho then
            button.nbkWho = button:CreateTexture(nil, "BACKGROUND", nil, -1)
            button.nbkWho:SetAllPoints(button)
        end
        local bar, c = BAR[kind], kind == "red" and RED or GREEN
        button.nbkWho:SetColorTexture(bar[1], bar[2], bar[3], bar[4])
        button.nbkWho:Show()
        if text and text.GetTextColor and not button.nbkColor then button.nbkColor = { text:GetTextColor() } end
        if text and text.SetTextColor then text:SetTextColor(c[1], c[2], c[3]) end
    else
        if button.nbkWho then button.nbkWho:Hide() end
        local c = button.nbkColor
        if c and text and text.SetTextColor then text:SetTextColor(c[1], c[2], c[3], c[4]) end
        button.nbkColor = nil
    end
end

local function kindOf(i)
    if not i then return nil end
    local key
    if V3.Settings.Get("who.players") and not secret(i.fullName) and type(i.fullName) == "string" then
        key = Names.Key(Names.FromUnitName(i.fullName))
    end
    if key and Blacklist.Find(key) then return "red" end
    if V3.Settings.Get("guilds.who") and Guilds.ForWho(i.fullGuildName) ~= nil then return "red" end
    if key and V3.Remember and V3.Remember.Find(key) then return "green" end
end

local function look(button, i, text)
    local ok, kind = pcall(kindOf, i)
    if not ok then kind = nil end
    return pcall(mark, button, text, kind) and kind or nil
end

function Who.Look(button, index)
    if not button then return nil end
    return look(button, info(index), nameText(button))
end

local function answer(button, data)
    if secret(data) then return nil end
    if type(data) == "table" and not (canaccesstable and not canaccesstable(data)) then
        if data.index == nil and (secret(data.fullName) or data.fullName ~= nil) then return data end
        data = data.index
    end
    if type(data) ~= "number" then data = button.index end
    return info(data)
end

local function scrollBox(frame)
    local box = frame.ScrollBox
    if not box or not box.ForEachFrame then return false end
    box:ForEachFrame(function(button, data) look(button, answer(button, data), nameText(button)) end)
    return true
end

function Who.Update()
    local lfg = _G.LFGWhoListFrame
    if lfg and lfg:IsShown() then scrollBox(lfg) end
    if not WhoFrame or not WhoFrame:IsShown() then return end
    if not scrollBox(WhoFrame) and WhoListScrollFrame and FauxScrollFrame_GetOffset then
        local offset = FauxScrollFrame_GetOffset(WhoListScrollFrame) or 0
        for i = 1, WHOS_TO_DISPLAY or 17 do
            local button = _G["WhoFrameButton" .. i]
            if button and button:IsShown() then Who.Look(button, offset + i) end
        end
    end
end

local theirs, busy = setmetatable({}, { __mode = "k" }), false
local function theirRow(r, filled)
    if busy then return end
    busy = true
    if filled then r.nbkColor = nil end
    look(r, type(r.info) == "table" and r.info or nil, r.name)
    busy = false
end
local function children(f) return type(f) == "table" and type(f.GetChildren) == "function" and { f:GetChildren() } or {} end
local function isTheirs(r)
    return type(r) == "table" and type(r.name) == "table" and type(r.name.SetTextColor) == "function" and type(r.act) == "table" and type(r.invite) == "table"
end
function Who.ScanEllesmere()
    for _, frame in ipairs(children(_G.LFGWhoListFrame)) do
        for _, body in ipairs(children(frame)) do
            for _, r in ipairs(children(body)) do
                if isTheirs(r) and not theirs[r] then
                    theirs[r] = true
                    hooksecurefunc(r.name, "SetTextColor", function() theirRow(r, true) end)
                    theirRow(r, true)
                end
            end
        end
    end
end

local function update() local ok, err = pcall(Who.Update); if not ok then V3.Error(err) end end

local queued = false
local function soon()
    if queued or not _G.LFGWhoListFrame or not V3.IsAddOnLoaded(EUI) then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        local ok, err = pcall(Who.ScanEllesmere)
        if not ok then V3.Error(err) end
    end)
end

local hooked = {}
local function hook(frame, also)
    if not frame or hooked[frame] then return end
    hooked[frame] = true
    local function fn() update(); if also then also() end end
    local box = frame.ScrollBox
    if box and box.Update then hooksecurefunc(box, "Update", fn) end
    frame:HookScript("OnShow", fn)
end
function Who.Hook()
    if WhoFrame and not hooked[WhoFrame] and type(WhoList_Update) == "function" then hooksecurefunc("WhoList_Update", update) end
    hook(WhoFrame)
    hook(_G.LFGWhoListFrame, soon)
end

V3.WhenAwake(function()
    pcall(Who.Hook)
    if V3.flavor ~= "forever" then return end
    V3.OnGame("ADDON_LOADED", function(name) if name == FOREVER_WINDOW or name == EUI then Who.Hook(); soon() end end)
    V3.OnGame("WHO_LIST_UPDATE", soon)
end)

local function again()
    pcall(Who.Update)
    for r in pairs(theirs) do theirRow(r) end
end
for _, event in ipairs({ "GUILDS_CHANGED", "BLACKLIST_CHANGED", "REMEMBER_CHANGED" }) do V3.On(event, again) end
V3.On("SETTING_CHANGED", function(id) if id == "guilds.who" or id == "who.players" then again() end end)

function Who.Describe(line)
    local lfg = _G.LFGWhoListFrame
    local rows, answers, kinds = 0, 0, {}
    if lfg and lfg.ScrollBox and lfg.ScrollBox.ForEachFrame then
        lfg.ScrollBox:ForEachFrame(function(button, data)
            rows = rows + 1
            if answer(button, data) then answers = answers + 1 end
            kinds[secret(data) and "secret" or type(data)] = true
        end)
    end
    local t, own = {}, 0
    for k in pairs(kinds) do t[#t + 1] = k end
    table.sort(t)
    for _ in pairs(theirs) do own = own + 1 end
    line("who list in the group finder:", lfg and "yes" or "no", " rows", rows, " known", answers, " data", #t > 0 and table.concat(t, ", ") or "-", " rows of Ellesmere", own)
end
