local _, V3 = ...
local Names = V3.Names

local Guids = {}
V3.Guids = Guids

local secret = Names.IsSecret

function Guids.Valid(guid)
    return not secret(guid) and type(guid) == "string" and guid:find("^Player%-%d+%-%x+$") ~= nil
end

local lists, order = {}, {}
local index = {}
local told, toldCount = {}, 0
local TOLD = 500

function Guids.AddList(id, spec)
    if not lists[id] then order[#order + 1] = id end
    lists[id], index[id] = spec, nil
end

local function indexOf(id)
    local t = index[id]
    if t then return t end
    t = {}
    for key, entry in pairs(lists[id].all()) do
        if type(entry.guid) == "string" then t[entry.guid] = key end
    end
    index[id] = t
    return t
end

local function forget() index, told, toldCount = {}, {}, 0 end
V3.On("BLACKLIST_CHANGED", forget)
V3.On("REMEMBER_CHANGED", forget)

local queue, showing = {}, nil

local function idOf(q) return q.list .. ":" .. (q.guid or q.from) .. ">" .. q.key end
local function declined()
    local state = V3.db.state
    if type(state.renameNo) ~= "table" then state.renameNo = {} end
    return state.renameNo
end
local function quiet()
    if InCombatLockdown() then return false end
    return not (V3.ChatLock and V3.ChatLock.Active())
end

function Guids.Waiting() return #queue end

local function nextQuestion()
    if showing or #queue == 0 or not quiet() then return end
    local q = table.remove(queue, 1)

    local spec = lists[q.list]
    local entry = spec.find(q.from)
    if not entry or entry.guid ~= q.guid or not V3.Settings.Get("names.askRename") then return nextQuestion() end
    q.entry, q.merge = entry, spec.find(q.key) ~= nil
    showing = q
    V3.Fire("RENAME_ASK", q, function(yes)
        if showing ~= q then return end
        showing = nil
        if yes then
            local key, err = spec.rename(q.from, q.name, q.realm, q.guid)
            if not key then V3.Error("rename " .. tostring(err)) end
        else
            declined()[idOf(q)] = time()
        end
        nextQuestion()
    end)
end
Guids.Next = nextQuestion

local function ask(q)
    if not V3.Settings.Get("names.askRename") then return end
    local id = idOf(q)
    if declined()[id] or showing and idOf(showing) == id then return end
    for _, w in ipairs(queue) do if idOf(w) == id then return end end
    queue[#queue + 1] = q
    nextQuestion()
end

local other = {}
function Guids.Other(key) return key ~= nil and other[key] == true end

function Guids.Note(guid, name, realm)
    if not V3.db or not Guids.Valid(guid) then return end
    local key, n, r = Names.Key(name, realm)

    if not key or told[guid] == key and not other[key] then return end
    if toldCount >= TOLD then told, toldCount = {}, 0 end
    told[guid], toldCount = key, toldCount + 1
    for _, id in ipairs(order) do
        local spec, idx = lists[id], indexOf(id)
        local here, from = spec.find(key), idx[guid]
        local before = from and from ~= key and spec.find(from)
        if before and before.guid == guid then
            ask({ list = id, from = from, key = key, name = n, realm = r, guid = guid })
        elseif here then
            if here.guid == nil then
                spec.setGuid(key, guid)
                idx[guid] = key
            elseif here.guid ~= guid then
                other[key] = true
            else
                other[key] = nil
            end
        end
    end
end

function Guids.Suggest(from, full)
    if not V3.db then return end
    local key, n, r = Names.Key(full)
    if not key or key == from then return end
    for _, id in ipairs(order) do
        local entry = lists[id].find(from)
        if entry then
            local C, confirmed = C_FriendList, true
            if type(entry.guid) == "string" and C and type(C.IsIgnoredByGuid) == "function" then
                local ok, yes = pcall(C.IsIgnoredByGuid, entry.guid)
                if ok and not secret(yes) and yes == false then confirmed = false end
            end
            if confirmed then ask({ list = id, from = from, key = key, name = n, realm = r, guid = entry.guid }) end
        end
    end
end

function Guids.NoteUnit(unit)
    if not unit or not UnitExists(unit) or not UnitIsPlayer(unit) then return end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or not Guids.Valid(guid) then return end
    local name, realm = Names.Unit(unit)
    Guids.Note(guid, name, realm)
end

local function safe(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then V3.Error(err) end
    end
end

V3.WhenAwake(function()
    V3.OnGame("PLAYER_TARGET_CHANGED", safe(function() Guids.NoteUnit("target") end))
    V3.OnGame("UPDATE_MOUSEOVER_UNIT", safe(function() Guids.NoteUnit("mouseover") end))
    for _, event in ipairs(V3.Mute.EVENTS) do
        V3.OnGame(event, safe(function(_, sender, _, _, _, _, _, _, _, _, _, guid) Guids.Note(guid, sender) end))
    end
    V3.OnGame("PLAYER_REGEN_ENABLED", safe(nextQuestion))
end)
V3.On("GROUP_JOINED", function(m) Guids.NoteUnit(m.unit) end)
V3.On("CHAT_LOCK", function(locked) if not locked then nextQuestion() end end)

local Blacklist = V3.Blacklist
Guids.AddList("blacklist", { find = Blacklist.Find, all = Blacklist.All, setGuid = Blacklist.SetGuid, rename = Blacklist.Rename })
