local _, V3 = ...
local Names, Classes, Reasons, Blacklist, Codec = V3.Names, V3.Classes, V3.Reasons, V3.Blacklist, V3.Codec
local copy = V3.Database.Copy

local Exchange = {}
V3.Exchange = Exchange

local FORMAT = 1

local lists, order = {}, {}
function Exchange.Register(id, spec)
    if not lists[id] then order[#order + 1] = id end
    lists[id] = spec
end
function Exchange.Get(id) return lists[id] end

function Exchange.Lists()
    local t = {}
    for _, id in ipairs(order) do
        if not lists[id].hidden then t[#t + 1] = { id = id, label = V3.L[lists[id].label] } end
    end
    return t
end

function Exchange.Export(o)
    o = o or {}
    local id = o.list or "blacklist"
    local spec, rows = lists[id], {}
    for _, entry in pairs(spec.entries(o)) do
        local key = spec.key(entry)
        if key and (not o.keys or o.keys[key]) then rows[#rows + 1] = { key = key, entry = entry } end
    end
    table.sort(rows, function(a, b) return a.key < b.key end)
    local doc = { format = FORMAT, list = id, game = V3.flavor, version = V3.version, entries = {} }
    for field, value in pairs(spec.meta and spec.meta(o) or {}) do
        if doc[field] == nil then doc[field] = value end
    end
    for i, r in ipairs(rows) do doc.entries[i] = spec.record(r.entry) end
    return "!NBK:" .. spec.name .. ":" .. Codec.Pack(doc), #rows
end

local OUT = { ["\\"] = "\\\\", ["|"] = "\\p", ["\n"] = "\\n", ["\r"] = "" }
function Exchange.Lines(o)
    o = o or {}
    local spec, keys, held = lists[o.list or "blacklist"], {}, 0
    local all = spec.entries({ from = o.from })
    local shown = o.sharedOnly and spec.entries({ sharedOnly = true, from = o.from }) or all
    for key, entry in pairs(all) do
        local k = spec.key(entry)
        if k and (not o.keys or o.keys[k]) then
            if shown[key] then keys[#keys + 1] = key else held = held + 1 end
        end
    end
    table.sort(keys)
    local lines = {}
    for i, key in ipairs(keys) do
        local fields = spec.row(all[key])
        for j = 1, #fields do fields[j] = tostring(fields[j] or ""):gsub("[\\|\n\r]", OUT) end
        lines[i] = table.concat(fields, "|")
    end
    return lines, held
end

function Exchange.Code(parsed)
    local spec = lists[parsed.list]
    local doc = { format = FORMAT, list = parsed.list, game = V3.flavor, version = V3.version, entries = {} }
    for i, e in ipairs(parsed.entries) do doc.entries[i] = spec.record(e.entry) end
    return "!NBK:" .. spec.name .. ":" .. Codec.Pack(doc)
end

local function coded(text)
    local doc = Codec.Unpack(text)
    if type(doc) ~= "table" or type(doc.entries) ~= "table" then return nil, "damaged" end
    if type(doc.format) ~= "number" or doc.format > FORMAT then return nil, "newer" end
    return doc.list, doc.entries
end

local MAX_WORDS_AFTER = 8
local function codeTries(text)
    local code = text:match("!NBK:%a+:([%w+/=%s]*)")
    if not code then return nil end
    local padded = code:match("^([^=]*=+)")
    if padded then return { padded } end
    local tries = { code }
    for _ = 1, MAX_WORDS_AFTER do
        code = code:match("^(.-%S)%s+%S+%s*$")
        if not code then break end
        tries[#tries + 1] = code
    end
    return tries
end

local IN = { ["\\"] = "\\", p = "|", n = "\n" }
local function split(line)
    local t = {}
    for part in (line .. "|"):gmatch("(.-)|") do t[#t + 1] = (part:gsub("\\(.)", IN)) end
    return t
end

local DOUBLED = 11
local function single(s) return (s:gsub("||", "|")) end

local function plain(text)
    local version, tag, body = text:match("^!NBK(%d+)!([^\n]*)\n?(.*)$")
    if not version then return nil, "no header" end
    if version ~= "1" then return nil, "newer" end
    if tag:find("||", 1, true) then tag, body = single(tag), single(body) end
    local id = tag:match("^|%s*(%S+)") or "blacklist"
    local spec, records = lists[id], {}
    if not spec or not spec.plain then return nil, "unknown list", id end
    for line in body:gmatch("[^\n]+") do
        if line:find("%S") then
            local fields = split(line)
            if #fields > DOUBLED then fields = split(single(line)) end
            records[#records + 1] = spec.plain(fields)
        end
    end
    return id, records
end

function Exchange.Parse(text)
    text = type(text) == "string" and text:gsub("\r\n?", "\n"):match("^%s*(.-)%s*$") or ""
    if text == "" then return nil, "empty" end

    local tries = codeTries(text)
    local id, records, which
    if tries then

        for i, try in ipairs(tries) do
            local tid, got = coded(try)
            if tid or i == 1 then id, records = tid, got end
            if tid or got ~= "damaged" then break end
        end
    else
        id, records, which = plain(text)
    end
    if not id then return nil, records, which end
    local spec = lists[id]
    if not spec then return nil, "unknown list", tostring(id) end

    local result = { list = id, entries = {}, skipped = 0 }
    for i = 1, #records do
        local record = records[i]
        local entry = type(record) == "table" and spec.parse(record)
        local key = entry and spec.key(entry)
        if key then result.entries[#result.entries + 1] = { key = key, entry = entry }
        else result.skipped = result.skipped + 1 end
    end
    return result
end

function Exchange.Classify(parsed)
    local spec, seen = lists[parsed.list], {}
    local c = { total = #parsed.entries, new = 0, known = 0 }
    for _, e in ipairs(parsed.entries) do
        if seen[e.key] or spec.has(e.key) then c.known = c.known + 1 else c.new = c.new + 1 end
        seen[e.key] = true
    end
    return c
end

function Exchange.Apply(parsed, mode)
    if #parsed.entries == 0 then return nil, "nothing to import" end
    local spec = lists[parsed.list]
    local counts = { added = 0, overwritten = 0, skipped = 0, removed = 0 }
    V3.Batch(function()
        if mode == "replace" then
            local keys = {}
            for _, e in ipairs(parsed.entries) do keys[e.key] = true end
            counts.removed = spec.retain(keys)
        end
        for _, e in ipairs(parsed.entries) do
            local what = spec.apply(e.entry, mode)
            counts[what] = counts[what] + 1
        end
    end)
    return counts
end

local TEXTS = { "name", "realm", "class", "role", "reason", "notes", "zone", "addedBy", "guid", "formerNames" }

local PLAIN = { "name", "realm", "class", "addedAt", "reason", "notes", "mute", "zone", "addedBy", "shareable", "guid" }

local function forever(name, realm, by)
    if realm == "" or realm:find("[%s%-]") or name:find("[%s%-]") or not by:find("%-%S*%d") then return name, realm end
    return Names.FromUnitName(name, realm)
end

local function keyOf(entry) return (Names.Key(entry.name, entry.realm)) end

local function over(old, entry, mode)
    local merged = copy(old)
    if mode == "replace" then merged.reason, merged.notes, merged.zone, merged.addedBy = "", "", "", "" end
    for field, value in pairs(entry) do merged[field] = value end
    return merged
end

Exchange.Register("blacklist", {
    name = "Blacklist", label = "Blacklist",
    entries = function(o)
        if not o.sharedOnly then return Blacklist.All() end
        local t = {}
        for key, entry in pairs(Blacklist.All()) do
            if entry.shareable ~= false then t[key] = entry end
        end
        return t
    end,
    key = keyOf,
    has = function(key) return Blacklist.Find(key) ~= nil end,
    record = function(e)
        local r = { addedAt = e.addedAt, mute = e.mute ~= false, shareable = e.shareable ~= false }
        for _, field in ipairs(TEXTS) do
            if e[field] ~= "" then r[field] = e[field] end
        end
        return r
    end,
    plain = function(f)
        if #f < 3 then return false end
        local r = {}
        for i, field in ipairs(PLAIN) do r[field] = f[i] end
        r.addedAt, r.mute, r.shareable = tonumber(f[4]), f[7] == "1", f[10] ~= "0"
        return r
    end,
    row = function(e)

        return { e.name, e.realm or "", e.class or "", tostring(e.addedAt or 0), e.reason or "", e.notes or "",
            e.mute ~= false and "1" or "0", e.zone or "", e.addedBy or "", e.shareable == false and "0" or "1", e.guid }
    end,
    parse = function(r)
        local e = Blacklist.Clean(r)
        if not e.name then return nil end
        local at = e.addedAt or 0
        local entry = { addedAt = at > 0 and at <= time() and at or nil, mute = e.mute ~= false, shareable = e.shareable ~= false }
        for _, field in ipairs(TEXTS) do
            if e[field] ~= "" then entry[field] = e[field] end
        end
        entry.name, entry.realm = forever(e.name, e.realm or "", e.addedBy or "")
        entry.realm = entry.realm or ""
        if not Classes.COLORS[e.class] then entry.class = nil end
        if not V3.Guids.Valid(entry.guid) then entry.guid = nil end
        if entry.formerNames and entry.formerNames:find("[|%c]") then entry.formerNames = nil end
        entry.reason = entry.reason and Reasons.Key(entry.reason)

        if entry.name:find("[|%c]") or (V3.flavor ~= "forever" and entry.name:find("%S%s+%S")) then return nil end
        return entry
    end,
    apply = function(entry, mode)
        local old = Blacklist.Find(keyOf(entry))
        if not old then
            local new = copy(entry)
            new.addedAt, new.reason, new.notes, new.zone = new.addedAt or time(), new.reason or "", new.notes or "", new.zone or ""
            return Blacklist.Put(new, { why = "import" }) and "added" or "skipped"
        elseif mode == "merge" then
            return "skipped"
        end
        Blacklist.Put(over(old, entry, mode), { replace = true, raw = true })
        return "overwritten"
    end,
    retain = function(keys)
        local gone = {}
        for key in pairs(Blacklist.All()) do if not keys[key] then gone[#gone + 1] = key end end
        return Blacklist.RemoveKeys("import", gone)
    end,
})

local Guilds = V3.Guilds
local GUILD_TEXTS = { "name", "realm", "reason", "notes", "addedBy" }
local GUILD_PLAIN = { "name", "realm", "addedAt", "reason", "notes", "addedBy", "shareable" }

local function guildKey(entry) return (Guilds.Key(entry.name, entry.realm)) end

local function ownGuild(key)
    if not (IsInGuild and IsInGuild()) then return false end
    local ok, name, _, _, realm = pcall(GetGuildInfo, "player")
    return ok and type(name) == "string" and Guilds.Key(name, realm) == key
end

Exchange.Register("guilds", {
    name = "Guilds", label = "Guilds", unit = "guilds", newOnly = true,
    entries = function(o)
        if not o.sharedOnly then return Guilds.All() end
        local t = {}
        for key, entry in pairs(Guilds.All()) do
            if entry.shareable ~= false then t[key] = entry end
        end
        return t
    end,
    key = guildKey,
    has = function(key) return Guilds.Find(key) ~= nil end,
    record = function(e)
        local r = { addedAt = e.addedAt, shareable = e.shareable ~= false }
        for _, field in ipairs(GUILD_TEXTS) do
            if e[field] ~= "" then r[field] = e[field] end
        end
        return r
    end,
    plain = function(f)
        if #f < 2 then return false end
        local r = {}
        for i, field in ipairs(GUILD_PLAIN) do r[field] = f[i] end
        r.addedAt, r.shareable = tonumber(f[3]), f[7] ~= "0"
        return r
    end,
    row = function(e)
        return { e.name, e.realm or "", tostring(e.addedAt or 0), e.reason or "", e.notes or "", e.addedBy or "",
            e.shareable == false and "0" or "1" }
    end,
    parse = function(r)
        local e = Guilds.Clean(r)
        if not e.name or e.name:find("[|%c]") then return nil end
        local _, name, realm = Guilds.Key(e.name, e.realm)
        if not name then return nil end
        local at = e.addedAt or 0
        local entry = { name = name, realm = realm, addedAt = at > 0 and at <= time() and at or nil, shareable = e.shareable ~= false }
        for _, field in ipairs({ "reason", "notes", "addedBy" }) do
            if type(e[field]) == "string" and e[field] ~= "" then entry[field] = e[field] end
        end
        entry.reason = entry.reason and Reasons.Key(entry.reason)
        return entry
    end,
    apply = function(entry, mode)
        local key = guildKey(entry)
        if ownGuild(key) then return "skipped" end
        local old = Guilds.Find(key)
        if not old then
            return Guilds.Put(copy(entry), { why = "import" }) and "added" or "skipped"
        elseif mode == "merge" then
            return "skipped"
        end
        Guilds.Put(over(old, entry, mode), { replace = true })
        return "overwritten"
    end,

})
