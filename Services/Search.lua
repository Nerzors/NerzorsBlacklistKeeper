local _, V3 = ...
local Names, Reasons = V3.Names, V3.Reasons

local Search = {}
V3.Search = Search

local FOLD = {}
for plain, letters in pairs({
    a = "àáâãäåāăą", c = "çćĉċč", d = "ďđð", e = "èéêëēĕėęě", g = "ĝğġģ", h = "ĥħ", i = "ìíîïĩīĭįı",
    j = "ĵ", k = "ķ", l = "ĺļľŀł", n = "ñńņňŉŋ", o = "òóôõöøōŏő", r = "ŕŗř", s = "śŝşš", t = "ţťŧ",
    u = "ùúûüũūŭůűų", w = "ŵ", y = "ýÿŷ", z = "źżž", ae = "æ", oe = "œ", ss = "ß", th = "þ", ["е"] = "ё",
}) do
    for letter in letters:gmatch("[\195-\223][\128-\191]") do FOLD[letter] = plain end
end

function Search.Fold(s) return (Names.Lower(s):gsub("[\195-\223][\128-\191]", FOLD)) end

function Search.Compile(query)
    local words = {}
    local rest = Search.Fold(query or ""):gsub('"([^"]*)"?', function(piece)
        piece = piece:match("^%s*(.-)%s*$")
        if piece ~= "" then words[#words + 1] = piece end
        return " "
    end)
    for word in rest:gmatch("%S+") do words[#words + 1] = word end
    if #words == 0 then return nil end
    return function(text)
        for _, word in ipairs(words) do
            if not text:find(word, 1, true) then return false end
        end
        return true
    end
end

function Search.ClassName(class)
    return class and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]
        or LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[class]) or ""
end

local function addedBy(entry)
    local by = entry.addedBy or ""
    if by == "" or by == Names.PlayerFull() or V3.db.ignore.chars[by] then return "" end
    return by:match("^(.-)%-") or by
end

function Search.Text(entry)
    return Search.Fold(table.concat({
        entry.name .. Names.RealmSuffix(entry.realm),
        Search.ClassName(entry.class), entry.class or "",
        Reasons.Text(entry.reason) or "", entry.notes or "", entry.zone or "", addedBy(entry), entry.source or "",

        table.concat(Names.Former(entry.formerNames), "\n"),
    }, "\n"))
end

local sources = {}
function Search.AddSource(fn) sources[#sources + 1] = fn end
Search.AddSource(V3.Blacklist.All)
Search.AddSource(function()
    local t = {}
    for _, row in ipairs(V3.Ignore.Rows()) do t[row.key] = row end
    return t
end)

function Search.All(query)
    local matches = Search.Compile(query)
    if not matches then return {} end
    local found = {}
    for _, source in ipairs(sources) do
        for key, e in pairs(source()) do
            local p = found[key]
            if not p then
                p = { key = key, who = { key = key, name = e.name, realm = e.realm }, entry = V3.Blacklist.Find(key), text = {} }
                found[key] = p
            end
            p.who.class = p.who.class or e.class
            p.text[#p.text + 1] = Search.Text(e)
        end
    end
    local start, out = Search.Fold(query):gsub('"', ""):match("^%s*(.-)%s*$"), {}
    for _, p in pairs(found) do
        if matches(table.concat(p.text, "\n")) then
            local name = Search.Fold(p.who.name .. Names.RealmSuffix(p.who.realm))
            p.name, p.text = name, nil
            p.rank = name:sub(1, #start) == start and 1 or matches(name) and 2 or 3
            out[#out + 1] = p
        end
    end
    table.sort(out, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    return out
end

local VALUE = {
    name = function(e) return Search.Fold(e.name) end,
    realm = function(e) return Search.Fold(e.realm or "") end,
    class = function(e) return Search.Fold(Search.ClassName(e.class)) end,
    reason = function(e) return Search.Fold(Reasons.Text(e.reason) or "") end,
    zone = function(e) return Search.Fold(e.zone or "") end,
    added = function(e) return e.addedAt or 0 end,
    seen = function(e) return e.lastSeen or 0 end,
}

function Search.List(list, query, o)
    o = o or {}
    local matches = Search.Compile(query)
    local value = type(o.sort) == "function" and o.sort or VALUE[o.sort or "name"] or error("no such sorting: " .. tostring(o.sort), 2)
    local out = {}
    for key, entry in pairs(list) do
        if (not o.filter or o.filter(entry, key)) and (not matches or matches(Search.Text(entry))) then
            out[#out + 1] = { key = key, entry = entry, by = value(entry), name = VALUE.name(entry) }
        end
    end
    table.sort(out, function(a, b)
        if a.by ~= b.by then
            local noA, noB = a.by == "" or a.by == 0, b.by == "" or b.by == 0
            if noA ~= noB then return noB end
            if o.desc then return a.by > b.by end
            return a.by < b.by
        end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    return out
end
