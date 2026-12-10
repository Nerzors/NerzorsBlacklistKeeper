local _, V3 = ...
local Blacklist, Names = V3.Blacklist, V3.Names

local Cleanup = {}
V3.Cleanup = Cleanup

local MONTH = 30 * 24 * 60 * 60

function Cleanup.Months() return math.max(1, V3.Settings.Get("data.cleanupMonths")) end

local function date(entry) return entry.lastSeen or entry.addedAt or 0 end

function Cleanup.Stale(months)
    local limit, keys = time() - (months or Cleanup.Months()) * MONTH, {}
    local all = Blacklist.All()
    for key, entry in pairs(all) do
        local d = date(entry)
        if not entry.pinned and d > 0 and d < limit then keys[#keys + 1] = key end
    end
    table.sort(keys, function(a, b)
        local x, y = date(all[a]), date(all[b])
        if x ~= y then return x < y end
        return Names.Lower(all[a].name) < Names.Lower(all[b].name)
    end)
    return keys
end

function Cleanup.Age(months)
    months = months or Cleanup.Months()
    return months == 1 and V3.L["1 month"] or V3.L["%d months"]:format(months)
end

function Cleanup.Prune(months, why)
    return Blacklist.RemoveKeys(why or "autoCleanup", Cleanup.Stale(months))
end

V3.WhenAwake(function()
    if not V3.Settings.Get("data.cleanup") then return end
    C_Timer.After(1, function()
        local months = Cleanup.Months()
        local n = Cleanup.Prune(months)
        if n > 0 then V3.Fire("CLEANUP_DONE", n, months) end
    end)
end)
