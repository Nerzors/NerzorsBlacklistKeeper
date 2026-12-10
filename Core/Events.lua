local _, V3 = ...

local listeners = {}
local depth, pending, order = 0, {}, {}

function V3.On(event, fn)
    local t = listeners[event]
    if not t then t = {}; listeners[event] = t end
    t[#t + 1] = fn
end

function V3.Fire(event, ...)
    local t = listeners[event]
    if not t then return end
    for i = 1, #t do
        local ok, err = pcall(t[i], ...)
        if not ok then V3.Error(err) end
    end
end

local frame = CreateFrame("Frame")
local game = {}
frame:SetScript("OnEvent", function(_, event, ...)
    local t = game[event]
    for i = 1, t and #t or 0 do
        local ok, err = pcall(t[i], ...)
        if not ok then V3.Error(err) end
    end
end)

function V3.OnGame(event, fn)
    local t = game[event]
    if not t then
        if not pcall(frame.RegisterEvent, frame, event) then return false end
        t = {}
        game[event] = t
    end
    t[#t + 1] = fn
    return true
end

function V3.Changed(event)
    if depth == 0 then
        V3.Fire(event)
    elseif not pending[event] then
        pending[event] = true
        order[#order + 1] = event
    end
end

local function finish(ok, ...)
    depth = depth - 1
    if depth == 0 then
        local events = order
        pending, order = {}, {}
        for _, event in ipairs(events) do V3.Fire(event) end
    end
    if not ok then error((...), 0) end
    return ...
end
function V3.Batch(fn, ...)
    depth = depth + 1
    return finish(pcall(fn, ...))
end
