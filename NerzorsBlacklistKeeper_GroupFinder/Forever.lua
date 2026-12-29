local V3 = _G.NBK
if not V3 then return end
local ui, Names, Blacklist, S = V3.UI, V3.Names, V3.Blacklist, V3.Settings
local GroupFinder = V3.GroupFinder

local Forever = {}
GroupFinder.Forever = Forever

local RED, GREEN = GroupFinder.RED, GroupFinder.GREEN
local EUI, WINDOW = "EllesmereUIGroupFinder", "Blizzard_GroupFinder_VanillaStyle"
local MOST = 40

local function on(id) return S.Get("groupfinder.enabled") and S.Get(id) end
local secret = Names.IsSecret

local function readable(t)
    if secret(t) or type(t) ~= "table" then return false end
    return not canaccesstable or canaccesstable(t) == true
end

local function ask(name, ...)
    local fn = C_LFGList and C_LFGList[name]
    if type(fn) ~= "function" then return nil end
    local ok, t = pcall(fn, ...)
    return ok and readable(t) and t or nil
end

local function count(info)
    local n = info.numMembers
    if secret(n) or type(n) ~= "number" then return 0 end
    return math.min(n, MOST)
end

function Forever.Group(id)
    if secret(id) or type(id) ~= "number" then return nil end
    local info = ask("GetSearchResultInfo", id)
    if not info then return nil end
    local g = { key = GroupFinder.Who(info.leaderName), listed = {} }
    if on("groupfinder.flagResults") then
        g.leader = g.key and Blacklist.Find(g.key) or nil
        g.listed[1] = g.leader
        local n = count(info)
        for i = 1, n > 1 and n or 0 do
            local m = ask("GetSearchResultPlayerInfo", id, i)
            local key = m and GroupFinder.Who(m.name)
            local e = key and key ~= g.key and Blacklist.Find(key)
            if e then g.listed[#g.listed + 1] = e end
        end
    end
    if #g.listed == 0 then g.remembered = GroupFinder.Remembered(g.key) end
    return g
end

local state = setmetatable({}, { __mode = "k" })
Forever.state = state

local function near(c, r, g, b) return math.abs(c[1] - r) < 0.01 and math.abs(c[2] - g) < 0.01 and math.abs(c[3] - b) < 0.01 end

local function colour(fs, st, c)
    local ok, r, g, b, a = pcall(fs.GetTextColor, fs)
    if not ok or secret(r) or secret(g) or secret(b) or secret(a) or type(r) ~= "number" then r = nil end
    local ours = r and st.own and near(st.own, r, g, b)
    if not ours then st.was = r and { r, g, b, a or 1 } or nil end
    if c then
        fs:SetTextColor(c[1], c[2], c[3])
        st.own = c
    else
        if ours and st.was then fs:SetTextColor(st.was[1], st.was[2], st.was[3], st.was[4]) end
        st.own = nil
    end
end

local BEHIND = { "DiscordIcon", "Level", "ClassIcon", "NewPlayerFriendlyIcon" }
local function star(row, nameFS, st, rating)
    if not st.star then
        st.star = row:CreateTexture(nil, "OVERLAY")
        st.star:SetSize(10, 10)
        st.num = row:CreateFontString(nil, "OVERLAY")
        st.num:SetFont(ui.font, 10, "")
        st.num:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
        st.num:SetPoint("LEFT", st.star, "RIGHT", 2, 0)
    end
    local after = type(row.level) == "table" and row.level or nameFS
    for _, k in ipairs(BEHIND) do
        local part = row[k]
        if type(part) == "table" and part.IsShown and part:IsShown() then after = part end
    end
    local c = ui:Theme().star
    st.star:SetTexture(ui:File("star")); st.star:SetVertexColor(c[1], c[2], c[3], 1)
    st.star:ClearAllPoints(); st.star:SetPoint("LEFT", after, "RIGHT", 6, 0)
    st.star:Show()
    st.num:SetText(tostring(rating)); st.num:Show()
end

local function mark(row, nameFS, id)
    local g = Forever.Group(id)
    local st = state[row]
    if not st then
        if not g or #g.listed == 0 and not g.remembered then return end
        st = {}
        state[row] = st
    end
    st.mark = g and (g.leader and "blacklist" or g.listed[1] and "member" or g.remembered and "remembered") or nil
    if st.stripe then st.stripe:Hide() end
    if st.star then st.star:Hide(); st.num:Hide() end
    if st.mark then
        if not st.stripe then
            st.stripe = row:CreateTexture(nil, "OVERLAY")
            st.stripe:SetPoint("TOPLEFT"); st.stripe:SetPoint("BOTTOMLEFT"); st.stripe:SetWidth(3)
        end
        local c = st.mark == "remembered" and GREEN or RED
        st.stripe:SetColorTexture(c[1], c[2], c[3], 1)
        st.stripe:Show()
    end
    colour(nameFS, st, st.mark == "blacklist" and RED or st.mark == "remembered" and GREEN or nil)
    if st.mark == "remembered" then star(row, nameFS, st, GroupFinder.Rating(g.remembered)) end
end

local TIP_WIDTH = 280
local box, under

local function lines(g)
    local L, t = V3.L, {}
    for _, e in ipairs(g.listed) do t[#t + 1] = GroupFinder.WarnLine(e) end
    local r = g.remembered
    if r then
        t[1] = ("|cff5cb85c%s:|r %s  %d/5"):format(L["Remembered"], Names.Display(r.name, r.realm), GroupFinder.Rating(r))
        if type(r.notes) == "string" and r.notes ~= "" then t[2] = "|cff888c99" .. L["Notes"] .. ":|r " .. Names.Note(r.notes) end
    end
    return t
end

local function tooltipOf(row)
    for _, tip in ipairs({ _G.LFGBrowseSearchEntryTooltip or false, _G.GameTooltip or false }) do
        if tip and tip.IsShown and tip:IsShown() then return tip end
    end
end

local function leave()
    under = nil
    if box then box:Hide() end
end

local function draw()
    local g = under and under:IsVisible() and Forever.Group(under.resultID)
    local t = g and lines(g) or {}
    if #t == 0 then if box then box:Hide() end return end
    if not box then
        box = CreateFrame("Frame", nil, UIParent)
        box:SetFrameStrata("TOOLTIP")
        box:SetClampedToScreen(true)
        ui:Fill(box, "BACKGROUND", "panel"):SetAllPoints()
        box.border = ui:Border(box, "danger")
        box.text = ui:Text(box, "", 12, "text")
        box.text:SetPoint("TOPLEFT", 10, -8); box.text:SetWidth(TIP_WIDTH - 20)
        Forever.box = box
    end
    box.border(g.remembered and "ok" or "danger")
    box.text:SetText(table.concat(t, "\n"))
    box:SetSize(TIP_WIDTH, math.ceil(ui:TextHeight(box.text)) + 16)
    box:ClearAllPoints()
    local tip = tooltipOf(under)
    if tip then box:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 0, -2) else box:SetPoint("TOPLEFT", under, "TOPRIGHT", 4, 0) end
    box:Show()
end

local function guarded(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then V3.Error(err) end
    end
end

local hovers = setmetatable({}, { __mode = "k" })
local function hover(row)
    if hovers[row] or not row.HookScript then return end
    hovers[row] = true
    row:HookScript("OnEnter", guarded(function(self) under = self; draw() end))
    row:HookScript("OnLeave", guarded(leave))
end

local function entry(row)
    if type(row) ~= "table" then return end
    local id, name = row.resultID, row.Name
    if not secret(id) and id == nil or type(name) ~= "table" or not name.SetTextColor then return end
    hover(row)
    mark(row, name, id)
    if under == row then draw() end
end

local function list()
    local bf = _G.LFGBrowseFrame
    return bf and bf.ScrollBox or _G.LFGBrowseFrameScrollBox
end
local function rows(fn)
    local sb = list()
    if sb and sb.ForEachFrame then sb:ForEachFrame(function(row) fn(row) end) end
end

local theirs, busy = setmetatable({}, { __mode = "k" }), false
local function children(f) return type(f) == "table" and type(f.GetChildren) == "function" and { f:GetChildren() } or {} end
local function isTheirs(r)
    if type(r) ~= "table" or type(r.IsObjectType) ~= "function" or not r:IsObjectType("Button") then return false end
    return type(r.name) == "table" and type(r.name.SetTextColor) == "function" and type(r.act) == "table" and type(r.zone) == "table" and type(r.slots) == "table"
end
local function theirRow(r)
    if busy then return end
    busy = true
    local ok, err = pcall(mark, r, r.name, r.resultID)
    if ok and under == r then ok, err = pcall(draw) end
    busy = false
    if not ok then V3.Error(err) end
end

function Forever.ScanEllesmere()
    for _, frame in ipairs(children(_G.LFGBrowseFrame)) do
        for _, body in ipairs(children(frame)) do
            for _, r in ipairs(children(body)) do
                if isTheirs(r) then
                    if not theirs[r] then
                        theirs[r] = true
                        hover(r)
                        hooksecurefunc(r.name, "SetTextColor", function() theirRow(r) end)
                    end
                    theirRow(r)
                end
            end
        end
    end
end

local queued = false
local function soon()
    if queued or not V3.IsAddOnLoaded(EUI) then return end
    queued = true
    C_Timer.After(0, guarded(function() queued = false; Forever.ScanEllesmere() end))
end

function Forever.Refresh()
    rows(entry)
    for r in pairs(theirs) do theirRow(r) end
end

local hooked = {}
local function once(key, there, fn)
    if hooked[key] or not there then return end
    hooked[key] = true
    fn()
end

function Forever.Hook()

    local mixin, old = _G.LFGBrowseSearchEntryMixin, _G.LFGBrowseSearchEntry_Update
    local method = type(mixin) == "table" and type(mixin.Update) == "function"
    once("row", method, function() hooksecurefunc(mixin, "Update", guarded(entry)) end)
    once("row", not method and type(old) == "function", function() hooksecurefunc("LFGBrowseSearchEntry_Update", guarded(entry)) end)
    local bf, sb = _G.LFGBrowseFrame, list()
    once("list", sb and type(sb.Update) == "function", function() hooksecurefunc(sb, "Update", guarded(function() rows(entry) end)) end)
    once("results", bf and type(bf.UpdateResults) == "function", function() hooksecurefunc(bf, "UpdateResults", soon) end)
    once("window", bf and bf.HookScript, function()
        bf:HookScript("OnShow", soon)
        bf:HookScript("OnHide", leave)
    end)
    if bf then soon() end
end

V3.On("SETTING_CHANGED", function(id) if id:find("^groupfinder%.") then Forever.Refresh() end end)
for _, event in ipairs({ "BLACKLIST_CHANGED", "REMEMBER_CHANGED" }) do V3.On(event, function() Forever.Refresh() end) end
V3.WhenAwake(function()
    Forever.Hook()
    V3.OnGame("ADDON_LOADED", function(name) if name == WINDOW or name == EUI then Forever.Hook() end end)
    V3.OnGame("LFG_LIST_SEARCH_RESULTS_RECEIVED", soon)
end)

local function form(name)
    if secret(name) then return "secret" end
    if type(name) ~= "string" or name == "" then return "none" end
    if name:find("%-.*%d") then return "with a server" end
    return name:find("-", 1, true) and "with a dash" or name:find(" ", 1, true) and "two words" or "one word"
end

V3.Diagnose.Add(75, "group finder on Forever", function(line)
    local function there(v) return v and "yes" or "no" end
    local bf, sb, mixin = _G.LFGBrowseFrame, list(), _G.LFGBrowseSearchEntryMixin
    line("window loaded", there(V3.IsAddOnLoaded(WINDOW)), " browse", there(bf), " list", there(sb), " list update", there(sb and sb.Update), " each row", there(sb and sb.ForEachFrame),
        " results", there(bf and bf.UpdateResults), " row method", there(type(mixin) == "table" and mixin.Update), " old function", there(_G.LFGBrowseSearchEntry_Update), " tooltip", there(_G.LFGBrowseSearchEntryTooltip))
    local C = C_LFGList or {}
    line("GetSearchResultInfo", there(C.GetSearchResultInfo), " GetSearchResultPlayerInfo", there(C.GetSearchResultPlayerInfo))
    local n, withId, withName, marked = 0, 0, 0, 0
    local leaders, members = {}, {}
    local function add(t, name) local k = form(name); t[k] = (t[k] or 0) + 1 end
    rows(function(row)
        n = n + 1
        local id = row.resultID
        if secret(id) or id ~= nil then withId = withId + 1 end
        if row.Name then withName = withName + 1 end
        if state[row] and state[row].mark then marked = marked + 1 end
        local info = not secret(id) and id ~= nil and ask("GetSearchResultInfo", id)
        if info then
            add(leaders, info.leaderName)
            for i = 1, count(info) do
                local m = ask("GetSearchResultPlayerInfo", id, i)
                add(members, m and m.name)
            end
        end
    end)
    line("rows", n, " with an id", withId, " with a name", withName, " marked", marked)
    for _, x in ipairs({ { "leaders:", leaders }, { "members:", members } }) do
        local t = {}
        for k, v in pairs(x[2]) do t[#t + 1] = k .. " " .. v end
        table.sort(t)
        line(x[1], #t > 0 and table.concat(t, ", ") or "(no results open)")
    end
    local own = 0
    for _ in pairs(theirs) do own = own + 1 end
    line("rows of EllesmereUIGroupFinder:", own)
end)

V3.Options.AddGroup("warn", { name = "In the group finder", options = {
    { type = "switch", set = "groupfinder.enabled", name = "Warnings in the group finder", text = "Switches everything below together." },
    { type = "switch", set = "groupfinder.flagResults", name = "Mark listed players", text = "Red: the leader is on your blacklist. Only a red edge: another member is.", dep = "groupfinder.enabled" },
    { type = "switch", set = "groupfinder.flagRemembered", name = "Highlight remembered players", text = "Green, with your rating.", dep = "groupfinder.enabled",
        shown = function() return V3.Remember ~= nil end },
} })
