local V3 = _G.NBK
if not V3 then return end
local ui, Names, Blacklist, Reasons, Classes, S = V3.UI, V3.Names, V3.Blacklist, V3.Reasons, V3.Classes, V3.Settings

local GroupFinder = {}
V3.GroupFinder = GroupFinder

local RED, GREEN = { 1, 0.35, 0.35 }, { 0.4, 0.85, 0.45 }
local STAR, GAP = 10, 1
local ALERT = "|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:14:14|t"
local EUI = "EllesmereUIGroupFinder"

local function on(id) return S.Get("groupfinder.enabled") and S.Get(id) end
local secret = Names.IsSecret

local function who(full)
    if full == nil or secret(full) or type(full) ~= "string" or full == "" then return nil end
    return Names.Key(Names.FromUnitName(full))
end

function GroupFinder.Leader(resultID)
    if resultID == nil or secret(resultID) or not C_LFGList or not C_LFGList.GetSearchResultInfo then return nil end
    local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
    if not ok or type(info) ~= "table" or secret(info) then return nil end
    return who(info.leaderName)
end

local function member(appID, index)
    if appID == nil or index == nil or secret(appID) or not C_LFGList or not C_LFGList.GetApplicantMemberInfo then return nil end
    local ok, full = pcall(C_LFGList.GetApplicantMemberInfo, appID, index)
    if not ok then return nil end
    return who(full)
end

local function remembered(key)
    if not key or not on("groupfinder.flagRemembered") or not V3.Remember or Blacklist.Find(key) then return nil end
    return V3.Remember.Find(key)
end

local function reason(entry)
    return entry.reason and entry.reason ~= "" and Reasons.Text(entry.reason) or V3.L["no reason logged"]
end

local function warnLine(entry)
    return ("%s |cffff6666%s:|r %s - %s"):format(ALERT, V3.L["Blacklisted"], Names.Display(entry.name, entry.realm), reason(entry))
end

local function sound()
    if S.Get("warn.sound") then V3.PlaySound(S.Get("warn.soundFile"), "WaterDrop") end
end

local function stripe(row, c)
    local t = row.nbkStripe
    if not t then
        t = row:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetPoint("TOPLEFT"); t:SetPoint("BOTTOMLEFT"); t:SetWidth(3)
        row.nbkStripe = t
    end
    t:SetColorTexture(c[1], c[2], c[3], 1)
    t:Show()
end

local function stars(row)
    if row.nbkStars then return row.nbkStars end
    local st = { tex = {} }
    for i = 1, 5 do
        st.tex[i] = row:CreateTexture(nil, "OVERLAY", nil, 7)
        st.tex[i]:SetSize(STAR, STAR)
        st.tex[i]:Hide()
    end
    st.num = row:CreateFontString(nil, "OVERLAY")
    st.num:SetFont(ui.font, 10, "")
    st.num:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
    st.num:Hide()
    row.nbkStars = st
    return st
end

local function clear(row)
    if row.nbkStripe then row.nbkStripe:Hide() end
    if row.nbkFlag then row.nbkFlag:Hide() end
    local st = row.nbkStars
    if st then for i = 1, 5 do st.tex[i]:Hide() end; st.num:Hide() end
end

function GroupFinder.Stars(row, nameFS, rating)
    local st = stars(row)
    local text, field, all = tonumber(nameFS:GetStringWidth()) or 0, tonumber(nameFS:GetWidth()) or 0, 5 * (STAR + GAP)
    for i = 1, 5 do st.tex[i]:Hide(); st.tex[i]:ClearAllPoints() end
    st.num:Hide(); st.num:ClearAllPoints()
    local c = { ui:Theme().star[1], ui:Theme().star[2], ui:Theme().star[3] }
    if field <= 0 or text + 4 + all <= field then
        for i = 1, 5 do
            local t = st.tex[i]
            t:SetTexture(ui:File(i <= rating and "star" or "star-empty"))
            t:SetVertexColor(c[1], c[2], c[3], 1)
            t:SetPoint("LEFT", nameFS, "LEFT", text + 4 + (i - 1) * (STAR + GAP), 0)
            t:Show()
        end
        return "full"
    end
    local t = st.tex[1]
    t:SetTexture(ui:File("star")); t:SetVertexColor(c[1], c[2], c[3], 1)
    t:SetPoint("LEFT", nameFS, "LEFT", math.max(0, math.min(text + 4, field - STAR - 10)), 0)
    t:Show()
    st.num:SetText(tostring(rating)); st.num:SetPoint("LEFT", t, "RIGHT", 2, 0); st.num:Show()
    return "compact"
end

local function rating(e) return math.max(0, math.min(5, math.floor((tonumber(e.rating) or 4) + 0.5))) end

function GroupFinder.Mark(row, nameFS, key, flag, active)
    row.nbkMark = nil
    clear(row)
    if not key or not nameFS or not nameFS.SetTextColor then return nil end
    if active ~= false and Blacklist.Find(key) then
        if flag then
            local f = row.nbkFlag
            if not f then
                f = row:CreateTexture(nil, "OVERLAY")
                f:SetTexture(ui:File("close")); f:SetSize(18, 18); f:SetPoint("LEFT", 2, 0)
                f:SetVertexColor(RED[1], RED[2], RED[3], 1)
                row.nbkFlag = f
            end
            f:Show()
        else
            stripe(row, RED)
        end
        nameFS:SetTextColor(RED[1], RED[2], RED[3])
        row.nbkMark = "blacklist"
        return "blacklist"
    end
    local e = remembered(key)
    if e then
        stripe(row, GREEN)
        nameFS:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
        GroupFinder.Stars(row, nameFS, rating(e))
        row.nbkMark = "remembered"
        return "remembered"
    end
end

local function entry(row)
    if type(row) ~= "table" then return end
    local key = GroupFinder.Leader(row.resultID)
    GroupFinder.Mark(row, row.Name or row.ActivityName, key, true, on("groupfinder.flagResults"))
end
GroupFinder.Entry = entry

local function tooltip(tip, resultID)
    if type(tip) ~= "table" or type(tip.AddLine) ~= "function" then return end
    local key = GroupFinder.Leader(resultID)
    local e = key and on("groupfinder.flagResults") and Blacklist.Find(key)
    if e then
        tip:AddLine(" ")
        tip:AddLine(warnLine(e), 1, 1, 1, true)
        if tip.Show then tip:Show() end
        return
    end
    local r = remembered(key)
    if not r then return end
    local L = V3.L
    tip:AddLine(" ")
    tip:AddDoubleLine(("|cff9b59b6NBK|r |cff5cb85c%s:|r %s"):format(L["Remembered"], Names.Display(r.name, r.realm)), V3.Remember.Stars(rating(r), 14), 1, 1, 1, 1, 1, 1)
    if type(r.notes) == "string" and r.notes ~= "" then tip:AddLine("|cff888c99" .. L["Notes"] .. ":|r " .. Names.Note(r.notes), 0.85, 0.95, 0.85, true) end
    if type(r.run) == "string" and r.run ~= "" then tip:AddLine("|cff888c99" .. L["Run"] .. ":|r " .. r.run, 0.75, 0.8, 0.75, true) end
    if tip.Show then tip:Show() end
end
GroupFinder.Tooltip = tooltip

local warnedApply = {}

local function band(dialog)
    local b = dialog.nbkBand
    if b then return b end
    b = CreateFrame("Frame", nil, UIParent)
    b:SetFrameStrata("DIALOG")
    b:SetHeight(30)
    b:SetPoint("BOTTOMLEFT", dialog, "TOPLEFT", 0, 2); b:SetPoint("BOTTOMRIGHT", dialog, "TOPRIGHT", 0, 2)
    ui:Fill(b, "BACKGROUND", "panel"):SetAllPoints()
    ui:Border(b, "danger")
    b.text = ui:Text(b, "", 13, "text")
    b.text:SetPoint("LEFT", 10, 0); b.text:SetPoint("RIGHT", -10, 0); b.text:SetWordWrap(false)
    dialog.nbkBand = b
    return b
end

local function apply(dialog, resultID)
    local key = on("groupfinder.warnApply") and GroupFinder.Leader(resultID)
    local e = key and Blacklist.Find(key)
    if not e then
        if dialog and dialog.nbkBand then dialog.nbkBand:Hide() end
        return
    end
    local b = band(dialog)
    b.text:SetText(warnLine(e))
    b:Show()
    if not warnedApply[resultID] then
        warnedApply[resultID] = true
        sound()
        Blacklist.Seen(e.name, e.realm)
    end
end
GroupFinder.Apply = apply

local warnedApplicant = {}

local function applicant(appID)
    if not on("groupfinder.warnApplicant") or appID == nil or warnedApplicant[appID] or not C_LFGList.GetApplicantInfo then return end
    local info = C_LFGList.GetApplicantInfo(appID)
    if type(info) ~= "table" then return end
    for i = 1, tonumber(info.numMembers) or 1 do
        local key = member(appID, i)
        local e = key and Blacklist.Find(key)
        if e then
            warnedApplicant[appID] = true
            V3.Print(V3.L["%s applies to your group - on your blacklist: %s"]:format(Names.Display(e.name, e.realm, Classes.Hex(e.class)), reason(e)))
            sound()
            Blacklist.Seen(e.name, e.realm)
            return
        end
    end
end
GroupFinder.Applicant = applicant

local function applicants()
    if not C_LFGList or not C_LFGList.GetApplicants then return end
    for _, id in ipairs(C_LFGList.GetApplicants() or {}) do applicant(id) end
end

local memberRows = setmetatable({}, { __mode = "k" })
local function memberRow(row, appID, index)
    if type(row) ~= "table" then return end
    memberRows[row] = true
    row.nbkApp, row.nbkIndex = appID, index
    pcall(GroupFinder.Mark, row, row.Name, member(appID, index), false, on("groupfinder.warnApplicant"))
end
GroupFinder.MemberRow = memberRow

local function memberTip(row)
    if type(row) ~= "table" or row.nbkMark ~= "blacklist" then return end
    local key = member(row.nbkApp, row.nbkIndex)
    local e = key and Blacklist.Find(key)
    local tip = _G.GameTooltip
    if not e or not tip then return end
    tip:AddLine(" ")
    tip:AddLine(warnLine(e), 1, 1, 1, true)
    tip:Show()
end
GroupFinder.MemberTip = memberTip

local rows, lines = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local busy = false

local function isButton(x)
    if type(x) ~= "table" or type(x.IsObjectType) ~= "function" then return false end
    local ok, yes = pcall(x.IsObjectType, x, "Button")
    return ok and yes
end
local function isRow(r) return isButton(r) and type(r.line3) == "table" and type(r.name) == "table" and type(r.name.SetTextColor) == "function" and r.mid ~= nil end
local function isLine(l) return isButton(l) and type(l.memberIdx) == "number" and type(l.name) == "table" and type(l.name.SetTextColor) == "function" and type(l.roles) == "table" and type(l.cells) == "table" end

local function markRow(r)
    if busy then return end
    busy = true
    pcall(GroupFinder.Mark, r, r.name, GroupFinder.Leader(r.resultID), false, on("groupfinder.flagResults"))
    busy = false
end
local function markLine(l)
    if busy then return end
    local block = l.GetParent and l:GetParent()
    busy = true
    pcall(GroupFinder.Mark, l, l.name, member(block and block.applicantID, l.memberIdx), false, on("groupfinder.warnApplicant"))
    busy = false
end

local function children(f) return type(f) == "table" and type(f.GetChildren) == "function" and { f:GetChildren() } or {} end

function GroupFinder.ScanEllesmere()
    local lf = _G.LFGListFrame
    for _, frame in ipairs(children(lf and lf.SearchPanel)) do
        for _, body in ipairs(children(frame)) do
            for _, r in ipairs(children(body)) do
                if isRow(r) then
                    if not rows[r] then rows[r] = true; hooksecurefunc(r.name, "SetTextColor", function() markRow(r) end) end
                    markRow(r)
                end
            end
        end
    end
    for _, frame in ipairs(children(lf and lf.ApplicationViewer)) do
        for _, body in ipairs(children(frame)) do
            for _, block in ipairs(children(body)) do
                for _, l in pairs(type(block.lines) == "table" and block.lines or {}) do
                    if isLine(l) then
                        if not lines[l] then lines[l] = true; hooksecurefunc(l.name, "SetTextColor", function() markLine(l) end) end
                        markLine(l)
                    end
                end
            end
        end
    end
end

local queued = false
local function soon()
    if queued or not V3.IsAddOnLoaded(EUI) then return end
    queued = true
    C_Timer.After(0, function() queued = false; GroupFinder.ScanEllesmere() end)
end
GroupFinder.Soon = soon

function GroupFinder.Refresh()
    local box = _G.LFGListFrame and _G.LFGListFrame.SearchPanel and _G.LFGListFrame.SearchPanel.ScrollBox
    if box and box.ForEachFrame then box:ForEachFrame(entry) end
    for r in pairs(rows) do markRow(r) end
    for l in pairs(lines) do markLine(l) end
    for row in pairs(memberRows) do memberRow(row, row.nbkApp, row.nbkIndex) end
end
V3.On("SETTING_CHANGED", function(id) if id:find("^groupfinder%.") then GroupFinder.Refresh() end end)
V3.On("BLACKLIST_CHANGED", function() GroupFinder.Refresh() end)

local hooked = false
local function hook()
    if hooked or not _G.LFGListFrame then return hooked end
    hooked = true
    local function h(name, fn) if _G[name] then hooksecurefunc(name, function(...) local ok, err = pcall(fn, ...); if not ok then V3.Error(err) end end) end end
    h("LFGListSearchEntry_Update", entry)
    h("LFGListUtil_SetSearchEntryTooltip", tooltip)
    h("LFGListApplicationDialog_Show", apply)
    h("LFGListApplicationViewer_UpdateApplicantMember", memberRow)
    h("LFGListApplicantMember_OnEnter", memberTip)
    h("LFGListSearchPanel_UpdateResults", soon)
    local d = _G.LFGListApplicationDialog
    if d then d:HookScript("OnHide", function(s) if s.nbkBand then s.nbkBand:Hide() end end) end
    local lf = _G.LFGListFrame
    if lf.SearchPanel and lf.SearchPanel.HookScript then lf.SearchPanel:HookScript("OnShow", soon) end
    if lf.ApplicationViewer and lf.ApplicationViewer.HookScript then lf.ApplicationViewer:HookScript("OnShow", soon) end
    soon()
    return true
end
GroupFinder.Hook = hook

if C_LFGList then
    V3.WhenAwake(hook)
    V3.OnGame("ADDON_LOADED", function(name) if name == "Blizzard_GroupFinder" or name == EUI then hook(); soon() end end)
    V3.OnGame("LFG_LIST_APPLICANT_LIST_UPDATED", function() applicants(); soon() end)
    V3.OnGame("LFG_LIST_APPLICANT_UPDATED", function(id) applicant(id); soon() end)
    V3.OnGame("LFG_LIST_SEARCH_RESULTS_RECEIVED", function() warnedApply = {} end)
    V3.OnGame("LFG_LIST_APPLICATION_STATUS_UPDATED", function() warnedApply = {} end)
    V3.OnGame("LFG_LIST_ACTIVE_ENTRY_UPDATE", function() warnedApplicant = {} end)
end

V3.Options.AddGroup("warn", { name = "In the group finder", options = {
    { type = "switch", set = "groupfinder.enabled", name = "Warnings in the group finder", text = "Switches everything below together." },
    { type = "switch", set = "groupfinder.flagResults", name = "Mark listed leaders", text = "Red in the search results, with a line in the group's tooltip.", dep = "groupfinder.enabled" },
    { type = "switch", set = "groupfinder.warnApply", name = "Warn before I apply", text = "When the leader is on your blacklist. The sound is the one of the warnings above.", dep = "groupfinder.enabled" },
    { type = "switch", set = "groupfinder.warnApplicant", name = "Warn about applicants", text = "When a listed player wants to join your group: a line in the chat, red in the list.", dep = "groupfinder.enabled" },
    { type = "switch", set = "groupfinder.flagRemembered", name = "Highlight remembered players", text = "Green, with your rating.", dep = "groupfinder.enabled",
        shown = function() return V3.Remember ~= nil end },
} })
