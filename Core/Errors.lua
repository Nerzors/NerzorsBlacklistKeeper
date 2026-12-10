local ADDON, V3 = ...

local MAX = 10
local list, handing = {}, false

local function keep(text)
    if issecretvalue and issecretvalue(text) then text = "(secret)" end
    text = tostring(text)
    local e = { text = text, count = 0 }
    for i, old in ipairs(list) do
        if old.text == text then e = table.remove(list, i) break end
    end
    e.count, e.at = e.count + 1, time()
    table.insert(list, 1, e)
    list[MAX + 1] = nil
end

function V3.Errors() return list end

function V3.Error(err)
    keep(err)
    handing = true
    pcall(geterrorhandler(), err)
    handing = false
end

local function seen(text)
    if handing or (issecretvalue and issecretvalue(text)) or type(text) ~= "string" then return end
    if text:find(ADDON .. "[/\\]") then keep(text) end
end

V3.WhenAwake(function()
    if BugGrabber and BugGrabber.RegisterCallback then
        BugGrabber.RegisterCallback(V3, "BugGrabber_BugGrabbed", function(_, err) seen(type(err) == "table" and err.message) end)
    elseif ScriptErrorsFrame and ScriptErrorsFrame.OnError and hooksecurefunc then
        hooksecurefunc(ScriptErrorsFrame, "OnError", function(_, text) seen(text) end)
    end
end)
