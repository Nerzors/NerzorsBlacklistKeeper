local _, V3 = ...
local ui = V3.UI

local TakeoverUI = {}
V3.TakeoverUI = TakeoverUI

local WIDTH, PAD, TOP, FOOT = 540, 30, 66, 58
local f, mode, preview, result, first
local switching = false
local due = false
local intro = false
local waiting
local paused = false

local SOURCE = { remember = "Remember", recents = "Recent groups", chat = "Chat filter & messages",
    ignoreManager = "Ignore manager", groupFinder = "Group finder", sync = "Sync", stats = "Statistics" }

local function T() return V3.Takeover end
local function state() return V3.db.state end

local function build()
    local L = V3.L
    f = ui:Window({ name = "Takeover", title = L["Your data from NBK 2"], width = WIDTH, height = 400, crest = true, key = "takeover",
        draw = function() TakeoverUI.Draw() end, onHide = function() TakeoverUI.Hidden() end })
    f:Place("CENTER", 0, 40)
    f.head = ui:Text(f, "", 14, "text"); f.head:SetWidth(WIDTH - 2 * PAD)
    f.rows = {}
    for i = 1, 5 do
        local name = ui:Text(f, "", 13, "muted"); name:SetWordWrap(false)
        local value = ui:Text(f, "", 13, "text", "RIGHT"); value:SetWordWrap(false)
        f.rows[i] = { name = name, value = value }
    end
    f.notes = {}
    for i = 1, 4 do f.notes[i] = ui:Text(f, "", 12, "muted"); f.notes[i]:SetWidth(WIDTH - 2 * PAD) end
    f.foot = ui:Line(f); f.foot:SetPoint("BOTTOMLEFT", 2, FOOT); f.foot:SetPoint("BOTTOMRIGHT", -2, FOOT)

    f.take = ui:Button(f, { text = L["Take over"], style = "pri", height = 30, minWidth = 150, onClick = function() TakeoverUI.Take() end })

    local function wake()
        switching = true
        state().takeoverAgain = true
        T().WakeMissing()
    end
    f.wake = ui:Button(f, { text = L["Switch on and reload"], height = 30, minWidth = 150, onClick = function()
        wake()
        V3.Print(V3.L["Type /reload to finish."])
    end })
    f.wake.before = wake
    f.next = ui:Button(f, { text = L["Next"], style = "pri", height = 30, minWidth = 150, onClick = function() f:Hide() end })
    f.close = ui:Button(f, { text = L["Close"], height = 30, minWidth = 110, onClick = function() f:Hide() end })
    for _, b in ipairs({ f.take, f.next }) do b:SetPoint("BOTTOMRIGHT", -PAD, 14) end
    TakeoverUI.frame = f
end

local function number(n) return n and n > 0 and tostring(n) or "-" end

local function counts(c)
    local L = V3.L
    return {
        { L["Blacklist"], number(c.blacklist) },
        { L["Remember"], number(c.remember) },
        { L["Recent groups"], number(c.recents) },
        { L["Messages"], c.messages > 0 and L["%d players"]:format(c.messages) or "-" },
        { L["Settings"], c.settings > 0 and L["%d changed"]:format(c.settings) or "-" },
    }
end

local function notesOf(c)
    local L, t = V3.L, {}
    if c.missing and #c.missing > 0 then
        local names = {}
        for i, key in ipairs(c.missing) do names[i] = L[SOURCE[key] or key] end
        t[#t + 1] = L["Off in NBK 2, so not included: %s. Switch them on to take them along."]:format(table.concat(names, ", "))
    end
    if c.chatWaits then t[#t + 1] = L["The messages come once the module \"Chat filter & messages\" is on."] end
    if c.oldForever and c.oldForever > 0 then
        t[#t + 1] = L["%d entries keep the name form of NBK 2.0 (first and second name apart). Check them on the blacklist."]:format(c.oldForever)
    end
    return t
end

function TakeoverUI.Draw()
    if not f or not f:IsShown() then return end
    local L = V3.L
    f:SetTitle(L["Your data from NBK 2"])
    local head, c
    if mode == "take" then
        head = T().Done() and L["Taken over already. Doing it again brings only what is missing; nothing comes twice."]
            or L["Take your blacklist, lists and settings over from NBK 2. What NBK already has stays."]
        c = preview
    else
        head = first and L["Your data from NBK 2 is here. NBK 2's data stays as it was: you can go back to it any time."]
            or L["Done. Only what was missing came; nothing came twice."]
        c = result
    end
    local y = TOP
    f.head:SetText(head)
    f.head:ClearAllPoints(); f.head:SetPoint("TOPLEFT", PAD, -y)
    y = y + math.ceil(ui:TextHeight(f.head)) + 16

    local rows = c and counts(c) or {}
    for i, r in ipairs(f.rows) do
        local row = rows[i]
        r.name:SetShown(row ~= nil); r.value:SetShown(row ~= nil)
        if row then
            r.name:SetText(row[1]); r.value:SetText(row[2])
            r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", PAD + 10, -y)
            r.value:ClearAllPoints(); r.value:SetPoint("TOPRIGHT", -PAD - 10, -y)
            y = y + 22
        end
    end
    if #rows > 0 then y = y + 8 end

    local notes = c and notesOf(c) or {}
    for i, n in ipairs(f.notes) do
        n:SetShown(notes[i] ~= nil)
        if notes[i] then
            n:SetText(notes[i])
            n:ClearAllPoints(); n:SetPoint("TOPLEFT", PAD, -y)
            y = y + math.ceil(ui:TextHeight(n)) + 8
        end
    end
    local wake = c and c.missing and #c.missing > 0 or false
    f.wake:SetShown(wake)
    if wake then
        f.wake:ClearAllPoints(); f.wake:SetPoint("TOPLEFT", PAD, -y)
        y = y + 30 + 8
    end

    f.take:SetShown(mode == "take")
    f.next:SetShown(mode == "done" and first)
    local main = mode == "take" and f.take or first and f.next or nil
    f.close:SetShown(main ~= f.next)
    f.close:ClearAllPoints()
    if main then f.close:SetPoint("RIGHT", main, "LEFT", -10, 0) else f.close:SetPoint("BOTTOMRIGHT", -PAD, 14) end
    f:SetHeight(y + 16 + FOOT)
end

local function show()
    if not f then build() end
    if not f.wake.secure then f.wake.secure = V3.SecureReload(f.wake, f.wake.before) end
    if f:IsShown() then TakeoverUI.Draw() else f:Show() end
end

function TakeoverUI.Open(why)
    local L = V3.L
    if not V3.db or V3.asleep then return end
    if InCombatLockdown() then waiting = why; return end
    switching = false
    if why == "first" or why == "again" then
        if not result then due = false; return end
        mode, first, intro = "done", why == "first", true
    else
        if not T().Available() then V3.Print(L["No data from NBK 2 found."]) return end
        mode, first, result, intro = "take", false, nil, false
        preview = T().Preview() or { blacklist = 0, remember = 0, recents = 0, messages = 0, settings = 0, missing = {} }
    end
    show()
end

function TakeoverUI.Take()
    local L = V3.L
    local res, why = T().Run()
    if not res then
        V3.Print(L["Nothing could be taken over."] .. (why and why ~= "nothing" and " (" .. why .. ")" or ""))
        return
    end
    mode, result = "done", res
    if res.oldForever > 0 then
        V3.Print(L["%d entries keep the name form of NBK 2.0 (first and second name apart). Check them on the blacklist."]:format(res.oldForever))
    end
    TakeoverUI.Draw()
end

function TakeoverUI.Hidden()
    if paused then return end
    due = false
    if not intro then return end
    intro = false
    if switching or V3.asleep then return end
    local who = V3.Intro.Due()
    if who then V3.Intro.Start(who) end
end

function TakeoverUI.WillShow() return due end

V3.WhenAwake(function()
    if _G.NBK_NO_INTRO then return end
    local Takeover, st = T(), state()
    local why
    if st.takeoverAgain then
        st.takeoverAgain = nil
        why = "again"
    elseif V3.Intro.Due() == "new" and Takeover.Available() and not Takeover.Done() then
        why = "first"
    end
    if not why then return end
    result = Takeover.Run()
    if not result then return end
    due = true
    C_Timer.After(2, function() TakeoverUI.Open(why) end)
end)

V3.OnGame("PLAYER_REGEN_DISABLED", function()
    if f and f:IsShown() then
        paused = true
        f:Hide()
    end
end)
V3.OnGame("PLAYER_REGEN_ENABLED", function()
    if paused then
        paused = false
        show()
    elseif waiting then
        local why = waiting
        waiting = nil
        TakeoverUI.Open(why)
    end
end)

V3.WhenOpen(function() V3.AddCommand("takeover", function() TakeoverUI.Open("command") end) end)
