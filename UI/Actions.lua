local _, V3 = ...
local ui, Main, Names, Classes, Blacklist, History, Ignore = V3.UI, V3.Main, V3.Names, V3.Classes, V3.Blacklist, V3.History, V3.Ignore

local Actions = {}
V3.Actions = Actions

local function name(entry) return Names.Display(entry.name, entry.realm, V3.Settings.Get("list.classColor") and Classes.Hex(entry.class) or nil) end
Actions.Name = name

local function recorded(n, source, fn)
    local before, run, records = {}, History.Run(), {}
    for _, r in ipairs(History.Manual()) do before[r] = true end
    if n > History.Size() then Blacklist.Run(source, fn) else V3.Batch(fn) end
    local list = History.Run() ~= run and History.Run().items or History.Manual()
    for _, r in ipairs(list) do
        if not before[r] then records[#records + 1] = r end
    end
    return records
end
local function restore(records)
    for i = #records, 1, -1 do History.Restore(records[i]) end
end

local function remove(keys, lift)
    local L = V3.L
    local records = recorded(#keys, "selection", function()
        for _, key in ipairs(keys) do Blacklist.RemoveKey(key, { lift = lift, why = "list" }) end
    end)
    if #records == 0 then return end
    local text = #records == 1 and L["Removed: %s"]:format(name(records[1].entry)) or L["Removed from the blacklist: %d"]:format(#records)
    Main:Say(text, function() V3.Batch(restore, records) end)
end

local function ignored(keys)
    local n, ours = 0, true
    for _, key in ipairs(keys) do
        if Ignore.Find(key) then
            n = n + 1
            ours = ours and Blacklist.Find(key).ignoredByNBK == true
        end
    end
    return n, ours
end

function Actions.Remove(list)
    local L, keys = V3.L, {}
    for _, key in ipairs(list) do if Blacklist.Find(key) then keys[#keys + 1] = key end end
    if #keys == 0 then return end
    if #keys == 1 and not V3.Settings.Get("list.askRemove") then return remove(keys) end
    local n, ours = ignored(keys)
    ui:Confirm({
        id = "remove", title = L["Remove"], danger = true, yes = L["Remove"], no = L["Cancel"],
        text = #keys == 1 and L["Remove %s from blacklist?"]:format(name(Blacklist.Find(keys[1]))) or L["Remove %d players from blacklist?"]:format(#keys),
        check = n == 1 and L["Also remove from the ignore list"] or n > 1 and L["Also remove them from the ignore list (%d)"]:format(n) or nil,
        checked = n > 0 and ours,
        onYes = function(lift) if n > 0 then remove(keys, lift) else remove(keys) end end,
    })
end

local function switch(field, texts)
    return function(list, on)
        local L, changed = V3.L, {}
        V3.Batch(function()
            for _, key in ipairs(list) do
                if Blacklist.Find(key) and Blacklist.Update(key, { [field] = on }) then changed[#changed + 1] = key end
            end
        end)
        if #changed == 0 then return end
        local text = #changed == 1 and L[texts[on and 1 or 2]]:format(name(Blacklist.Find(changed[1]))) or L[texts[on and 3 or 4]]:format(#changed)
        Main:Say(text, function()
            V3.Batch(function()
                for _, key in ipairs(changed) do if Blacklist.Find(key) then Blacklist.Update(key, { [field] = not on }) end end
            end)
        end)
    end
end
Actions.Mute = switch("mute", { "Muted: %s", "No longer muted: %s", "Muted: %d players", "No longer muted: %d players" })
Actions.Pin = switch("pinned", { "Pinned: %s", "No longer pinned: %s", "Pinned: %d players", "No longer pinned: %d players" })
Actions.Share = switch("shareable", { "Shareable: %s", "Private: %s", "Shareable: %d players", "Private: %d players" })

local function shownName(key)
    local entry = Blacklist.Find(key)
    if entry then return name(entry) end
    local _, n, r = Names.Key(Ignore.Find(key))
    return name({ name = n, realm = r })
end

local function unignore(keys, also)
    local L, there, players = V3.L, {}, {}
    for _, key in ipairs(keys) do
        local full = Ignore.Find(key)
        if full then
            local entry = Blacklist.Find(key)
            there[#there + 1] = key
            players[#players + 1] = { key = key, full = full, ours = entry ~= nil and entry.ignoredByNBK == true }
        end
    end
    if #there == 0 then return false end
    local text = #there == 1 and L["No longer ignored: %s"]:format(shownName(there[1])) or L["No longer ignored: %d players"]:format(#there)
    local records = recorded(#there, "ignoreManager", function() Ignore.RemoveKeys(there, also, "list") end)
    Main:Say(text, function()
        V3.Batch(function()
            restore(records)
            for _, p in ipairs(players) do
                Ignore.Add(p.full)
                if p.ours then Blacklist.Update(p.key, { ignoredByNBK = true }) end
            end
        end)
    end)
    return true
end

function Actions.Ignore(key, on, who)
    local L, entry = V3.L, Blacklist.Find(key) or who
    if not entry then return end
    if on then
        local ok, err = Ignore.Add(entry.name, entry.realm)
        Main:Say(ok and L["Ignored on this character: %s"]:format(name(entry)) or L[err])
        return ok
    end
    return unignore({ key })
end

function Actions.Unignore(list)
    local L, keys, listed, pinned = V3.L, {}, 0, 0
    for _, key in ipairs(list) do
        if Ignore.Find(key) then
            keys[#keys + 1] = key
            local entry = Blacklist.Find(key)
            if entry then
                listed = listed + 1
                if entry.pinned then pinned = pinned + 1 end
            end
        end
    end
    if #keys == 0 then return end
    if #keys == 1 and not V3.Settings.Get("list.askRemove") then return unignore(keys) end
    local text = #keys == 1 and L["Remove %s from the game's ignore list?"]:format(shownName(keys[1])) or L["Remove %d selected players from the game's ignore list?"]:format(#keys)

    if pinned > 0 then text = text .. "\n\n" .. L["Pinned among them: %d"]:format(pinned) end
    ui:Confirm({
        id = "unignore", title = L["Remove from ignore list"], danger = true, yes = L["Remove"], no = L["Cancel"], text = text,
        check = listed == 1 and L["Also remove from the blacklist"] or listed > 1 and L["Also remove them from the blacklist (%d)"]:format(listed) or nil,
        onYes = function(also) unignore(keys, also) end,
    })
end

function Actions.FromIgnore(list)
    local L, keys, fulls = V3.L, {}, {}
    for _, key in ipairs(list) do
        local full = Ignore.Find(key)
        if full and not Blacklist.Find(key) then keys[#keys + 1], fulls[#fulls + 1] = key, full end
    end
    if #keys == 0 then return end
    Ignore.Import(fulls, "list")
    if #keys == 1 then Main:Select(keys[1]) end
    Main:Say(#keys == 1 and L["added %s"]:format(shownName(keys[1])) or L["Added to the blacklist: %d"]:format(#keys), function()
        V3.Batch(function()
            for _, key in ipairs(keys) do Blacklist.RemoveKey(key, { why = "undo" }) end
        end)
    end)
end

function Actions.Copy(key, who)
    local entry = Blacklist.Find(key) or who
    if entry then ui:CopyBox({ title = V3.L["Copy name"], text = entry.name .. Names.RealmSuffix(entry.realm) }) end
end

local parts = {}
function Actions.AddMenu(order, fn)
    parts[#parts + 1] = { order = order, fn = fn }
    table.sort(parts, function(a, b) return a.order < b.order end)
end

function Actions.Menu(key, who)
    local items = {}
    local function add(text, onClick, o)
        local item = { text = text, onClick = onClick }
        for k, v in pairs(o or {}) do item[k] = v end
        items[#items + 1] = item
    end
    for _, p in ipairs(parts) do
        local ok, err = pcall(p.fn, add, key, Blacklist.Find(key), Blacklist.Find(key) or who)
        if not ok then V3.Error(err) end
    end
    if #items > 0 then ui:Menu(nil, items) end
end

Actions.AddMenu(10, function(add, key, entry, who)
    local L = V3.L
    if entry then
        add(L["Edit blacklist entry"], function() V3.EditPlayer(key) end)
        add(entry.pinned and L["Unpin"] or L["Pin"], function() Actions.Pin({ key }, not entry.pinned) end)
        local muted = entry.mute ~= false
        add(muted and L["Unmute"] or L["Mute"], function() Actions.Mute({ key }, not muted) end)
        if V3.Sync then add(entry.shareable ~= false and L["Mark private"] or L["Mark shareable"], function() Actions.Share({ key }, entry.shareable == false) end) end
    elseif who then
        local from = Ignore.Find(key) ~= nil
        add(L["Add to blacklist"], function()
            if from then Actions.FromIgnore({ key }) else V3.AddPlayer({ key = key, name = who.name, realm = who.realm, class = who.class }) end
        end)
    end
    if who and Ignore.Available() then
        local on = Ignore.Find(key) ~= nil
        add(on and L["No longer ignore"] or L["Ignore on this character"], function() Actions.Ignore(key, not on, who) end)
    end
end)
Actions.AddMenu(90, function(add, key, entry, who)
    local L = V3.L
    if not who then return end
    add(L["Copy name"], function() Actions.Copy(key, who) end)
    if not entry then return end
    add(nil, nil, { separator = true })
    add(L["Remove from blacklist"], function() Actions.Remove({ key }) end, { danger = true })
end)
