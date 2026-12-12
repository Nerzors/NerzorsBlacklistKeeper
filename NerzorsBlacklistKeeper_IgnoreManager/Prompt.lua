local V3 = _G.NBK
if not V3 then return end
local ui, Names, Blacklist, Manager, S = V3.UI, V3.Names, V3.Blacklist, V3.IgnoreManager, V3.Settings

local Prompt = {}
V3.IgnorePrompt = Prompt

local SHOWN = 12

local function where(j)
    local by = type(j.by) == "string" and j.by:match("^(.-)%-") or j.by
    return by and by ~= "" and (" (%s)"):format(V3.L["planned on %s"]:format(by)) or ""
end

function Prompt.Show()
    local L, jobs = V3.L, Manager.Jobs()
    if #jobs == 0 then return end
    local lines, off, onto = {}, 0, 0
    for i, x in ipairs(jobs) do
        local j = x.job
        if j.op == "del" and Blacklist.Find(x.key) then off = off + 1 end
        if j.op == "add" and not Blacklist.Find(x.key) then onto = onto + 1 end
        if i <= SHOWN then
            local fail = j.failed == "full" and " - " .. L["last time the list was full"] or ""
            lines[#lines + 1] = ("%s %s%s%s"):format(j.op == "add" and "+" or "-", Names.Display(j.name, j.realm), where(j), fail)
        end
    end
    if #jobs > SHOWN then lines[#lines + 1] = L["and %d more"]:format(#jobs - SHOWN) end

    local checks, kinds = {}, {}
    local function box(kind, text, on) checks[#checks + 1] = { text, on }; kinds[#kinds + 1] = kind end
    if off > 0 then box("off", off == 1 and L["Also remove from the blacklist"] or L["Also remove them from the blacklist (%d)"]:format(off), false) end
    if onto > 0 and not S.Get("ignore.autoImport") then box("on", onto == 1 and L["Also put on the blacklist"] or L["Also put them on the blacklist (%d)"]:format(onto), S.Get("ignore.ask")) end
    box("auto", L["From now on automatically"], false)
    local function states(t)
        local o = {}
        for i, kind in ipairs(kinds) do o[kind] = t[i] end
        return o
    end
    ui:Confirm({
        id = "ignoreQueue", title = L["Ignore manager"],
        text = (#jobs == 1 and L["1 change was planned for this character:"] or L["%d changes were planned for this character:"]:format(#jobs)) .. "\n\n" .. table.concat(lines, "\n"),
        yes = L["Run now"], no = L["Later"], extra = L["Discard"], checks = checks, enter = false,
        onYes = function(_, t)
            local o = states(t)
            if o.auto then
                S.Set("ignore.autoQueue", true)

                if o.on ~= nil then S.Set("ignore.autoQueueBlacklist", o.on and true or false) end
            end
            local done, failed, wentOff, cameOn = Manager.Run(o.off, o.on)
            V3.Print(L["Ignore manager - planned changes done: %d, failed: %d"]:format(done, failed))
            if wentOff > 0 then V3.Print(L["Removed from the blacklist: %d"]:format(wentOff)) end
            if cameOn > 0 then V3.Print(L["Put on the blacklist: %d"]:format(cameOn)) end
        end,
        onExtra = function(_, t)
            if states(t).auto then S.Set("ignore.autoQueue", true) end
            V3.Print(L["Planned changes discarded: %d"]:format(Manager.Discard()))
        end,
    })
end

V3.On("IGNORE_QUEUE", Prompt.Show)
