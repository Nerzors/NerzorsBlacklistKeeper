local V3 = _G.NBK
if not V3 then return end
local ui, Names, Blacklist, Reasons, S = V3.UI, V3.Names, V3.Blacklist, V3.Reasons, V3.Settings

local GroupFinder = {}
V3.GroupFinder = GroupFinder

local RED, GREEN = { 1, 0.35, 0.35 }, { 0.4, 0.85, 0.45 }
GroupFinder.RED, GroupFinder.GREEN = RED, GREEN
local STAR, GAP = 10, 1
local ALERT = "|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:14:14|t"

local function on(id) return S.Get("groupfinder.enabled") and S.Get(id) end
local secret = Names.IsSecret

function GroupFinder.Who(full)
    if full == nil or secret(full) or type(full) ~= "string" or full == "" then return nil end
    return Names.Key(Names.FromUnitName(full))
end

function GroupFinder.Leader(resultID)
    if resultID == nil or secret(resultID) or not C_LFGList or not C_LFGList.GetSearchResultInfo then return nil end
    local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
    if not ok or type(info) ~= "table" or secret(info) then return nil end
    return GroupFinder.Who(info.leaderName)
end

function GroupFinder.Remembered(key)
    if not key or not on("groupfinder.flagRemembered") or not V3.Remember or Blacklist.Find(key) then return nil end
    return V3.Remember.Find(key)
end

function GroupFinder.Reason(entry)
    return entry.reason and entry.reason ~= "" and Reasons.Text(entry.reason) or V3.L["no reason logged"]
end

function GroupFinder.WarnLine(entry)
    return ("%s |cffff6666%s:|r %s - %s"):format(ALERT, V3.L["Blacklisted"], Names.Display(entry.name, entry.realm), GroupFinder.Reason(entry))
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

function GroupFinder.Rating(e) return math.max(0, math.min(5, math.floor((tonumber(e.rating) or 4) + 0.5))) end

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
    local e = GroupFinder.Remembered(key)
    if e then
        stripe(row, GREEN)
        nameFS:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
        GroupFinder.Stars(row, nameFS, GroupFinder.Rating(e))
        row.nbkMark = "remembered"
        return "remembered"
    end
end
