local _, V3 = ...
local Schema = V3.Schema

local Database = {}
V3.Database = Database

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end
Database.Copy = copy

local function putAside(db, where, key, value)
    local list = db.broken
    list[#list + 1] = { section = where, key = tostring(key), value = copy(value), at = time() }
    while #list > Schema.MAX_BROKEN do table.remove(list, 1) end
end

local check

local function checkRecord(db, shape, v, where)
    for field, want in pairs(shape) do
        local x = v[field]
        if type(want) == "table" and want.need then
            if not check(db, want.need, x, where .. "." .. field) then return false end
        elseif type(want) == "string" and want:find("!", 1, true) then
            if type(x) ~= want:sub(1, -2) or x == "" then return false end
        end
    end
    local aside = false
    for field, want in pairs(shape) do
        local x = v[field]
        if type(want) == "string" then
            if x ~= nil and type(x) ~= (want:gsub("!", "")) then
                if not aside then putAside(db, where, field, v) end
                aside = true
                v[field] = nil
            end
        elseif not want.need then
            if x ~= nil and not check(db, want, x, where .. "." .. field) then
                putAside(db, where, field, x)
                v[field] = nil
            end
            if v[field] == nil and (want.map or want.list) then v[field] = {} end
        end
    end
    return true
end

function check(db, shape, v, where)
    if shape == "any" then return true end
    if type(shape) == "string" then return type(v) == shape end
    if type(v) ~= "table" then return false end
    if shape.map then
        local bad
        for k, x in pairs(v) do
            if type(k) ~= "string" or not check(db, shape.map, x, where .. "." .. k) then
                bad = bad or {}
                bad[#bad + 1] = k
            end
        end
        for _, k in ipairs(bad or {}) do
            putAside(db, where, k, v[k])
            v[k] = nil
        end
        return true
    elseif shape.list then

        local keys, good, dirty = {}, {}, false
        for k in pairs(v) do
            if type(k) == "number" then keys[#keys + 1] = k
            else putAside(db, where, k, v[k]); dirty = true end
        end
        table.sort(keys)
        for i, k in ipairs(keys) do
            if k ~= i then dirty = true end
            if check(db, shape.list, v[k], where .. "." .. k) then good[#good + 1] = v[k]
            else putAside(db, where, k, v[k]); dirty = true end
        end
        if dirty then
            for k in pairs(v) do v[k] = nil end
            for i, x in ipairs(good) do v[i] = x end
        end
        return true
    end
    return checkRecord(db, shape, v, where)
end

local function tidy(db)
    local broken = db.broken
    if type(broken) ~= "table" then
        db.broken = {}
        if broken ~= nil then putAside(db, "NBKStoreDB", "broken", broken) end
    end
    for name, shape in pairs(Schema.SECTIONS) do
        local v = db[name]
        if v ~= nil and type(v) ~= "table" then
            putAside(db, "NBKStoreDB", name, v)
            v = nil
        end
        db[name] = v or {}
        check(db, shape, db[name], name)
    end
end

function Database.Open()
    V3.db, V3.fresh, Database.err = nil, false, nil

    local saved = NBKStoreDB
    local db
    if type(saved) == "table" and next(saved) ~= nil then
        db = saved
    else
        db = { version = Schema.VERSION, broken = {} }
        V3.fresh = saved == nil or type(saved) == "table"
        if not V3.fresh then putAside(db, "NBKStoreDB", "NBKStoreDB", saved) end
    end

    local version = db.version
    if type(version) ~= "number" or version < 1 or version ~= math.floor(version) then
        version = 1
    end
    if version > Schema.VERSION then return "newer" end

    if version < Schema.VERSION then
        local work = copy(db)
        for n = version, Schema.VERSION - 1 do
            local ok, err = pcall(Schema.STEPS[n], work)
            if not ok then
                Database.err = ("%d: %s"):format(n, tostring(err))
                return "convert"
            end
        end

        NBKBackupDB = { version = version, at = time(), db = db }
        db = work
    end

    db.version = Schema.VERSION
    tidy(db)
    NBKStoreDB = db
    V3.db = db
    return "ok"
end
