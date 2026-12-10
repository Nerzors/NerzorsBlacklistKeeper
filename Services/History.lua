local _, V3 = ...
local Blacklist = V3.Blacklist
local copy = V3.Database.Copy

local History = {}
V3.History = History

History.MIN, History.MAX = 5, 25

local function store() return V3.db and V3.db.history end

function History.Size()
    return math.max(History.MIN, math.min(History.MAX, math.floor(V3.Settings.Get("data.historySize") + 0.5)))
end
function History.Manual() local h = store(); return h and h.manual or {} end
function History.Run() local h = store(); return h and h.cleanup or nil end

local function trim(h)
    for i = #h.manual, History.Size() + 1, -1 do h.manual[i] = nil end
end

V3.On("BLACKLIST_REMOVED", function(key, entry, info)

    if info.run or info.why == "undo" then return end
    local h = store()
    table.insert(h.manual, 1, { key = key, entry = copy(entry), at = time(), lifted = info.lifted })
    trim(h)
    V3.Changed("HISTORY_CHANGED")
end)

V3.On("BLACKLIST_RUN", function(run)
    store().cleanup = { source = run.why, at = run.at, items = run.items }
    V3.Changed("HISTORY_CHANGED")
end)

V3.On("SETTING_CHANGED", function(id)
    if id ~= "data.historySize" or not store() then return end
    trim(store())
    V3.Changed("HISTORY_CHANGED")
end)

local function drop(h, record)
    for i, r in ipairs(h.manual) do
        if r == record then table.remove(h.manual, i) return end
    end
    if not h.cleanup then return end
    for i, r in ipairs(h.cleanup.items) do
        if r == record then table.remove(h.cleanup.items, i) break end
    end
    if #h.cleanup.items == 0 then h.cleanup = nil end
end

function History.Restore(record)
    local h = store()
    if not h then return nil, "not ready" end
    local entry, err = Blacklist.Put(record.entry, { why = "restore", raw = true })
    if entry and record.lifted then Blacklist.IgnoreAgain(entry) end
    if entry or err == "already blacklisted" then
        drop(h, record)
        V3.Changed("HISTORY_CHANGED")
    end
    return entry, err
end

function History.RestoreRun()
    local run, n = History.Run(), 0
    if not run then return 0 end
    V3.Batch(function()
        local items = {}
        for i, r in ipairs(run.items) do items[i] = r end
        for _, r in ipairs(items) do if History.Restore(r) then n = n + 1 end end
    end)
    return n
end
