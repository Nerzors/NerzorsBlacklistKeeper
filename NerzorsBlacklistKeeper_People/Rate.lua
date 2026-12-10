local V3 = _G.NBK
if not V3 then return end
local ui, Names, Classes, Blacklist, History, Group, Remember, S = V3.UI, V3.Names, V3.Classes, V3.Blacklist, V3.History, V3.Group, V3.Remember, V3.Settings

local Rate = {}
V3.Rate = Rate

local MAX, TOGETHER, QUIET, SETTLE = 5, 300, 15, 2
local WIDTH, PAD, TOP, ROW, FOOT = 480, 26, 60, 38, 58

local function on() return S.Get("remember.enabled") end

local f
local state = { players = {}, run = nil }

local function shown(p) return Names.Display(p.name, p.realm, Classes.Hex(p.class)) end

local function say(text, undo)
    state.said, state.undo = text, undo
    if f then Rate:Draw() end
end

local function rate(p, n)
    local L, e = V3.L, Remember.Find(p.key)
    local run = state.run and state.run.text
    if e then
        local old = { rating = e.rating, run = e.run or "" }
        Remember.Update(p.key, { rating = n, run = run or old.run })
        return say(L["%s: %d stars."]:format(shown(p), n), function()
            if Remember.Find(p.key) then Remember.Update(p.key, old) end
        end)
    end
    local entry, key = Remember.Add({ name = p.name, realm = p.realm, class = p.class, rating = n, run = run })
    if not entry then return end
    say(L["Remembered: %s, %d stars."]:format(shown(p), n), function() Remember.Remove({ key }) end)
end

local function makeRow(parent)
    local L = V3.L
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ROW - 4)
    r.bg = ui:Fill(r, "BACKGROUND", "elev"); r.bg:SetAllPoints()
    r.class = V3.ClassIcon(r, 20); r.class:SetPoint("LEFT", 8, 0)
    r.name = ui:Text(r, "", 13, "text"); r.name:SetWordWrap(false)
    r.name:SetPoint("LEFT", 36, 0); r.name:SetPoint("RIGHT", -230, 0)
    r.stars = ui:Stars(r, { size = 18, onRate = function(n) rate(r.player, n) end })
    r.stars:SetPoint("RIGHT", -112, 0)
    r.badge = ui:Badge(r); r.badge:SetPoint("RIGHT", -112, 0)
    r.black = ui:Button(r, { text = L["Blacklist"], height = 24, style = "danger",
        onClick = function() V3.AddPlayer({ key = r.player.key, name = r.player.name, realm = r.player.realm, class = r.player.class, zone = state.run and state.run.text }) end })
    r.black:SetPoint("RIGHT", -8, 0)
    return r
end

local function build()
    local L = V3.L
    f = ui:Window({ name = "Rate", title = L["Rate group"], width = WIDTH, height = 200, key = "rate", draw = function() Rate:Draw() end,
        onHide = function() state.players, state.key, state.run, state.said, state.undo = {}, nil, nil, nil, nil end })
    f:Place("CENTER", 0, 140)
    f.info = ui:Text(f, "", 13, "muted"); f.info:SetWordWrap(true)
    f.info:SetPoint("TOPLEFT", PAD, -TOP); f.info:SetWidth(WIDTH - 2 * PAD)
    f.rows = {}
    for i = 1, MAX do f.rows[i] = makeRow(f) end
    f.said = ui:Text(f, "", 12, "muted"); f.said:SetWordWrap(false)
    f.said:SetPoint("BOTTOMLEFT", PAD, 24)
    f.undo = ui:Link(f, { text = L["Undo"], key = "accent", onClick = function()
        local undo = state.undo
        state.said, state.undo = nil, nil
        if undo then undo() end
        Rate:Draw()
    end })
    f.undo:SetPoint("LEFT", f.said, "RIGHT", 8, 0)
    f.done = ui:Button(f, { text = L["Done"], style = "pri", onClick = function() f:Hide() end })
    f.done:SetPoint("BOTTOMRIGHT", -PAD, 18)
    Rate.frame = f
end

local function runLine(run)
    local L = V3.L
    local t = run.text .. ", " .. (run.onTime and L["in time"] or L["over time"])
    if run.clock then t = t .. " (" .. run.clock .. ")" end
    return t
end

function Rate:Draw()
    if not f or not f:IsShown() then return end
    local L = V3.L
    f:SetTitle(state.key and L["Mythic+ finished"] or L["Rate group"])
    local info = L["A click on a star remembers the player."]
    if state.run then info = runLine(state.run) .. "\n" .. info end
    f.info:SetText(info)
    local y = TOP + math.ceil(ui:TextHeight(f.info)) + 12
    for i, r in ipairs(f.rows) do
        local p = state.players[i]
        r:SetShown(p ~= nil)
        if p then
            r.player = p
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", PAD, -y); r:SetPoint("TOPRIGHT", -PAD, -y)
            y = y + ROW
            local class = r.class:Class(p.class)
            r.name:SetPoint("LEFT", class and 36 or 10, 0)
            r.name:SetText(shown(p))
            local listed, e = Blacklist.Find(p.key), Remember.Find(p.key)
            r.stars:SetShown(not listed); r.black:SetShown(not listed); r.badge:SetShown(listed ~= nil)
            if listed then r.badge:Set(L["Blacklist"], "danger") else r.stars:Set(e and e.rating or 0) end
        end
    end
    f.said:SetText(state.said or "")
    f.said:SetWidth(math.min(ui:TextWidth(f.said) + 2, WIDTH - 2 * PAD - f.done:GetWidth() - 60))
    f.undo:SetShown(state.undo ~= nil)
    f:SetHeight(y + FOOT)
end

function Rate.Open(players, o)
    o = o or {}
    if not f then build() end
    local list, more = {}, o.more and f:IsShown()
    if more then for _, p in ipairs(state.players) do list[#list + 1] = p end end
    for _, p in ipairs(players) do
        local twice = false
        for _, q in ipairs(list) do if q.key == p.key then twice = true end end
        if not twice then list[#list + 1] = { key = p.key, name = p.name, realm = p.realm, class = p.class } end
    end
    while #list > MAX do table.remove(list, 1) end
    if not more then state.said, state.undo = nil, nil end
    state.players, state.key, state.run = list, o.key, o.run
    f:Show()
    Rate:Draw()
end

function Rate.CanGroup() return on() and Group.IsParty() and #Group.Members() > 0 end

function Rate.Group()
    if not Rate.CanGroup() then return false end
    Rate.Open(Group.Members())
    return true
end

local lastRun = -1e9
local waiting

local function quiet() return GetTime() - lastRun < QUIET or f ~= nil and f:IsShown() and state.key == true end

local function offer(players)
    local now, pick = GetTime(), {}
    for _, m in ipairs(players) do
        if now - (m.since or now) >= TOGETHER and not Blacklist.Find(m.key) and not Remember.Find(m.key) then pick[#pick + 1] = m end
    end
    if #pick == 0 then return end
    if InCombatLockdown() then
        waiting = waiting or {}
        for _, m in ipairs(pick) do waiting[#waiting + 1] = m end
        return
    end
    if not quiet() then Rate.Open(pick, { more = true }) end
end

V3.On("GROUP_LEFT", function(list, wasRaid)
    if not on() or wasRaid then return end
    if S.Get("remember.askLeave") or S.Get("remember.askMateLeave") and #list == 1 then offer(list) end
end)
V3.On("GROUP_MATE_LEFT", function(m, wasRaid)
    if on() and S.Get("remember.askMateLeave") and (not wasRaid or S.Get("remember.askInRaid")) then offer({ m }) end
end)

local function secret(...)
    for i = 1, select("#", ...) do if Names.IsSecret((select(i, ...))) then return true end end
    return false
end

function Rate.Clock(ms)
    if type(ms) ~= "number" or ms <= 0 then return nil end
    local s = math.floor(ms / 1000)
    local h, m = math.floor(s / 3600), math.floor(s % 3600 / 60)
    s = s % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

function Rate.Finished()
    local CM = C_ChallengeMode
    if type(CM) ~= "table" then return nil end
    local map, level, ms, onTime
    if type(CM.GetChallengeCompletionInfo) == "function" then
        local ok, t = pcall(CM.GetChallengeCompletionInfo)
        if ok and type(t) == "table" then map, level, ms, onTime = t.mapChallengeModeID, t.level, t.time, t.onTime end
    elseif type(CM.GetCompletionInfo) == "function" then
        local ok, a, b, c, d = pcall(CM.GetCompletionInfo)
        if ok then map, level, ms, onTime = a, b, c, d end
    end
    if secret(map, level, ms, onTime) or type(map) ~= "number" or map == 0 or type(CM.GetMapUIInfo) ~= "function" then return nil end
    local ok, name = pcall(CM.GetMapUIInfo, map)
    local text = ok and not secret(name) and Names.FormatRun(name, level)
    if not text then return nil end
    return { text = text, onTime = onTime == true, clock = Rate.Clock(ms) }
end

if V3.flavor == "retail" then
    V3.OnGame("CHALLENGE_MODE_COMPLETED", function()
        if not on() or not S.Get("remember.askMplus") or GetTime() - lastRun < 5 then return end

        local run, players = Rate.Finished(), Group.Members()
        if #players == 0 then return end
        lastRun = GetTime()
        C_Timer.After(SETTLE, function() Rate.Open(players, { key = true, run = run }) end)
    end)
end

V3.OnGame("PLAYER_REGEN_ENABLED", function()
    local list = waiting
    waiting = nil
    if list and not quiet() then Rate.Open(list, { more = true }) end
end)

for _, event in ipairs({ "REMEMBER_CHANGED", "BLACKLIST_CHANGED" }) do V3.On(event, function() Rate:Draw() end) end

V3.AddCommand("rate", function()
    if not Rate.Group() then V3.Print(V3.L["Rate the players of your party: only in a party, not alone and not in a raid."]) end
end)
V3.Launcher.AddMenu(function()
    if Rate.CanGroup() then return { text = V3.L["Rate group"], onClick = Rate.Group } end
end)
