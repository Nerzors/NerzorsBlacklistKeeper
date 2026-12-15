local _, V3 = ...
local Names = V3.Names

local ChatLock = {}
V3.ChatLock = ChatLock

local RECHECK = 5

local inEncounter = false

local function yes(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, ...)
    return ok and not Names.IsSecret(v) and v == true
end

local function knowsLockdown()
    return type(C_ChatInfo) == "table" and type(C_ChatInfo.InChatMessagingLockdown) == "function"
end

local function pvp()
    if type(IsInInstance) ~= "function" then return false end
    local ok, inside, kind = pcall(IsInInstance)
    if not ok or Names.IsSecret(inside) or Names.IsSecret(kind) then return false end
    return inside == true and (kind == "pvp" or kind == "arena")
end

local function locked()
    if not knowsLockdown() then return false end
    if inEncounter then return true end
    if yes(C_ChatInfo.InChatMessagingLockdown) then return true end
    if type(C_ChallengeMode) == "table" and yes(C_ChallengeMode.IsChallengeModeActive) then return true end
    return pvp()
end

function ChatLock.Outgoing()
    return knowsLockdown() and yes(C_ChatInfo.InChatMessagingLockdown)
end

local filters = {}
local state = false

local function api()
    local U = ChatFrameUtil
    if U and U.AddMessageEventFilter then return U.AddMessageEventFilter, U.RemoveMessageEventFilter end
    return ChatFrame_AddMessageEventFilter, ChatFrame_RemoveMessageEventFilter
end

local function senderApi()
    local U = ChatFrameUtil
    if type(U) == "table" and type(U.AddSenderNameFilter) == "function" then return U.AddSenderNameFilter, U.RemoveSenderNameFilter end
end

local function put(f, on)
    if f.on == on then return end
    local add, remove
    if f.events then add, remove = api() else add, remove = senderApi() end
    local call = on and add or remove

    if not call then return end
    if f.events then
        for _, event in ipairs(f.events) do pcall(call, event, f.fn) end
    else
        pcall(call, f.fn)
    end
    f.on = on
end

function ChatLock.Filter(events, fn)
    local list = {}
    if events[1] then
        for _, e in ipairs(events) do list[#list + 1] = e end
    else
        for e in pairs(events) do list[#list + 1] = e end
        table.sort(list)
    end
    local f = { events = list, fn = fn, on = false }
    filters[#filters + 1] = f
    put(f, not state)
end

function ChatLock.SenderFilter(fn)
    if not senderApi() then return false end
    local f = { fn = fn, on = false }
    filters[#filters + 1] = f
    put(f, not state)
    return true
end

function ChatLock.Active() return state end

local watching = false
local function watch()
    if watching then return end
    watching = true
    C_Timer.After(RECHECK, function()
        watching = false
        ChatLock.Check()
    end)
end

function ChatLock.Check()

    if inEncounter and type(IsEncounterInProgress) == "function" then
        local ok, v = pcall(IsEncounterInProgress)
        if ok and not Names.IsSecret(v) and v == false then inEncounter = false end
    end
    local now = locked()
    if now then watch() end
    if now == state then return end
    state = now
    for _, f in ipairs(filters) do put(f, not now) end
    V3.Fire("CHAT_LOCK", now)
end

if knowsLockdown() then
    V3.OnGame("ENCOUNTER_START", function() inEncounter = true; ChatLock.Check() end)
    V3.OnGame("ENCOUNTER_END", function() inEncounter = false; ChatLock.Check() end)
    for _, event in ipairs({
        "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
        "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "CHALLENGE_MODE_RESET", "ADDON_RESTRICTION_STATE_CHANGED",
    }) do
        V3.OnGame(event, function() ChatLock.Check() end)
    end
end

V3.WhenAwake(function() ChatLock.Check() end)
