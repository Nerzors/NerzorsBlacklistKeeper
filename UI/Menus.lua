local _, V3 = ...
local Names, Classes, Reasons, Blacklist = V3.Names, V3.Classes, V3.Reasons, V3.Blacklist

local Menus = {}
V3.Menus = Menus

Menus.TAGS = {
    "PLAYER", "PARTY", "RAID", "RAID_PLAYER", "TARGET", "FOCUS", "ENEMY_PLAYER", "BATTLEGROUND", "ARENAENEMY",
    "FRIEND", "FRIEND_OFFLINE", "BN_FRIEND", "GUILD", "GUILD_OFFLINE", "RECENT_ALLY", "RECENT_ALLY_OFFLINE",
    "COMMUNITIES_GUILD_MEMBER", "COMMUNITIES_MEMBER", "CHAT_USER", "CHAT_ROSTER", "WHO",
}

local sections = {}
function Menus.Add(order, fn)
    sections[#sections + 1] = { order = order, fn = fn }
    table.sort(sections, function(a, b) return a.order < b.order end)
end

local function text(v) return not Names.IsSecret(v) and type(v) == "string" and v ~= "" end

local function battleNet(id)
    local info = C_BattleNet and C_BattleNet.GetAccountInfoByID and C_BattleNet.GetAccountInfoByID(id)
    local game = info and info.gameAccountInfo
    if not game or Names.IsSecret(game.wowProjectID) or game.wowProjectID ~= WOW_PROJECT_ID then return nil end
    local name = game.characterName

    if V3.flavor ~= "forever" then return text(game.realmName) and name or nil, game.realmName end

    if text(name) and name:find(" ", 1, true) then return name end
end

local function player(context)
    local unit = context.unit
    local key, name, realm = Names.UnitKey(unit)
    if key then
        pcall(V3.Guilds.OfUnit, unit)
        return { key = key, name = name, realm = realm, class = Classes.OfUnit(unit) }
    end

    local full, server
    if context.bnetIDAccount ~= nil then
        full, server = battleNet(context.bnetIDAccount)
    else
        full, server = text(context.name) and context.name or context.chatTarget, context.server
    end

    if not text(full) or full:find("|", 1, true) then return nil end
    if V3.flavor ~= "forever" and full:find("-", 1, true) then server = nil end
    key, name, realm = Names.Key(Names.FromUnitName(full, server))
    return key and { key = key, name = name, realm = realm } or nil
end

local function inject(_, root, context)
    local p = type(context) == "table" and player(context)
    if not p or p.key == Names.UnitKey("player") then return end
    root:CreateDivider()
    root:CreateTitle("|cff9b59b6NBK|r")
    for _, s in ipairs(sections) do
        local ok, err = pcall(s.fn, root, p)
        if not ok then V3.Error(err) end
    end
end

local function recorder(lines, item)
    local r = {}
    function r:CreateButton(text)
        if item then item.sub = true; return recorder(nil, item) end
        local it = { text = text }
        lines[#lines + 1] = it
        return recorder(nil, it)
    end
    function r:CreateTitle() end
    function r:CreateDivider() end
    function r:SetScrollMode() end
    return r
end
function Menus.Lines(p)
    local lines = {}
    for _, s in ipairs(sections) do
        local from = #lines
        local ok, err = pcall(s.fn, recorder(lines), p)
        if not ok then V3.Error(err) end
        for i = from + 1, #lines do lines[i].order = s.order end
    end
    return lines
end

function Menus.Available() return Menu ~= nil and Menu.ModifyMenu ~= nil end

V3.WhenAwake(function()
    if not Menu or not Menu.ModifyMenu then return end
    for _, tag in ipairs(Menus.TAGS) do Menu.ModifyMenu("MENU_UNIT_" .. tag, inject) end
end)

local MANY, ROW = 15, 20

local function add(p, reason)
    local entry, err = Blacklist.Add({ name = p.name, realm = p.realm, class = p.class, reason = reason })
    if not entry then V3.Print(V3.L["could not add:"] .. " " .. V3.L[err]) end
end

local function listed(root, p, entry)
    local L = V3.L
    root:CreateButton(L["Edit blacklist entry"], function() V3.EditPlayer(p.key) end)
    local muted = entry.mute ~= false
    root:CreateButton(muted and L["Unmute"] or L["Mute"], function()
        if not Blacklist.Update(p.key, { mute = not muted }) then return end
        local shown = Names.Display(entry.name, entry.realm, Classes.Hex(entry.class))
        V3.Print((muted and L["unmuted %s"] or L["muted %s"]):format(shown))
    end)
    root:CreateButton(L["Remove from blacklist"], function()
        local ok, err = Blacklist.RemoveKey(p.key)
        if not ok then V3.Print(L["could not remove:"] .. " " .. L[err]) end
    end)
end

Menus.Add(10, function(root, p)
    local L = V3.L
    local entry = Blacklist.Find(p.key)
    if entry then return listed(root, p, entry) end
    root:CreateButton(L["Add to blacklist"], function() add(p) end)
    local reasons = Reasons.Presets()
    local sub = root:CreateButton(L["Add to blacklist with reason"])
    for _, reason in ipairs(reasons) do sub:CreateButton(Reasons.Text(reason), function() add(p, reason) end) end
    if #reasons > MANY then sub:SetScrollMode(MANY * ROW) end
    sub:CreateButton(L["More..."], function() V3.AddPlayer(p) end)
end)
