local _, V3 = ...
local Names, Reasons = V3.Names, V3.Reasons
local copy = V3.Database.Copy
local C = C_AddOns

local Takeover = {}
V3.Takeover = Takeover

local DAY, MAX_MESSAGES = 86400, 500
local function forever() return V3.flavor == "forever" end
local function count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end
local function G(name) local t = _G[name]; return type(t) == "table" and t or nil end
local function str(v) return type(v) == "string" and v ~= "" end
local function earlier(a, b) if type(a) == "number" and (type(b) ~= "number" or a < b) then return a end return b end
local function later(a, b) if type(a) == "number" and (type(b) ~= "number" or a > b) then return a end return b end

local NBK2 = V3.NBK2
Takeover.SOURCES = {
    { key = "remember",      folder = NBK2 .. "_RememberMe",    module = "people" },
    { key = "recents",       folder = NBK2 .. "_Recents",       module = "people" },
    { key = "chat",          folder = NBK2 .. "_ChatFilters",   module = "chat" },
    { key = "ignoreManager", folder = NBK2 .. "_IgnoreManager", module = "ignoreManager" },
    { key = "groupFinder",   folder = NBK2 .. "_GroupFinder",   module = "groupFinder", retail = true },
    { key = "sync",          folder = NBK2 .. "_Sync",          module = "sync" },
    { key = "stats",         folder = NBK2 .. "_Statistics" },
}

local function call(fn, ...) if not fn then return nil end local ok, a, b = pcall(fn, ...); if ok then return a, b end end
local function exists(folder)
    if C and C.DoesAddOnExist then return call(C.DoesAddOnExist, folder) == true end
    local _, title, _, _, reason = call((C and C.GetAddOnInfo) or GetAddOnInfo, folder)
    return title ~= nil and reason ~= "MISSING"
end
local function onDemand(folder) return call((C and C.IsAddOnLoadOnDemand) or IsAddOnLoadOnDemand, folder) and true or false end
local function enabled(folder)
    local state = call((C and C.GetAddOnEnableState) or GetAddOnEnableState, folder)
    if state == nil then state = call((C and C.GetAddOnEnableState) or GetAddOnEnableState, nil, folder) end
    return type(state) == "number" and state > 0 or state == true
end

local function installed(s) return (not s.retail or V3.flavor == "retail") and exists(s.folder) end

local function fetch(s)
    if installed(s) and not V3.IsAddOnLoaded(s.folder) and onDemand(s.folder) and enabled(s.folder) then
        call((C and C.LoadAddOn) or LoadAddOn, s.folder)
    end
end
local function wasOn(s)
    if not installed(s) then return false end
    if onDemand(s.folder) then return enabled(s.folder) end
    return V3.IsAddOnLoaded(s.folder)
end

local function bare(s)
    if type(s) ~= "string" then return s end
    local n = s:match("^(.-)%-")
    return n and (n .. "-") or s
end
local function charKey(k) return forever() and bare(k) or k end

local function oldForm(e)
    return forever() and type(e.realm) == "string" and e.realm ~= "" and not e.realm:find("[%d%s]")
        and not e.name:find(" ", 1, true)
end

local function player(e, counted)
    if type(e) ~= "table" or not str(e.name) then return nil end
    local x = copy(e)
    x.classColor = nil
    local key, name, realm
    if oldForm(x) then
        key = Names.Key(x.name)
        if counted then counted.oldForever = counted.oldForever + 1 end
    else
        key, name, realm = Names.Key(x.name, x.realm)
        if key then x.name, x.realm = name, realm end
    end
    if not key then return nil end
    if forever() and str(x.addedBy) then x.addedBy = bare(x.addedBy) end
    return key, x
end

local function lift(e, shareable)
    if type(e.reason) == "string" then e.reason = Reasons.Key(e.reason) end
    if e.shareable == nil then e.shareable = shareable end
    if e.encounterCount == nil then e.encounterCount = 0 end
    if e.pinned == nil then e.pinned = false end
    return e
end

local function joinEntries(older, newer)
    local a, b = older.notes or "", newer.notes or ""
    if b ~= "" and b ~= a then older.notes = (a ~= "") and (a .. " / " .. b) or b end
    if not str(older.reason) then older.reason = newer.reason end
    older.encounterCount = (older.encounterCount or 0) + (newer.encounterCount or 0)
    older.lastSeen = later(older.lastSeen, newer.lastSeen)
    for _, f in ipairs({ "class", "role", "zone", "addedBy" }) do if not str(older[f]) then older[f] = newer[f] end end
    for _, f in ipairs({ "pinned", "mute", "ignoredByNBK" }) do older[f] = (older[f] or newer[f]) and true or false end
end

local function joinRemembered(a, b)
    local newer, older = a, b
    if (b.addedAt or 0) > (a.addedAt or 0) then newer, older = b, a end
    local x, y = newer.notes or "", older.notes or ""
    if y ~= "" and y ~= x then newer.notes = (x ~= "") and (x .. " / " .. y) or y end
    return newer
end

local function joinRecent(a, b)
    a.count = math.max(a.count or 0, b.count or 0)
    a.firstSeen = earlier(a.firstSeen, b.firstSeen)
    a.lastSeen = later(a.lastSeen, b.lastSeen)
    for _, f in ipairs({ "class", "zone" }) do if not str(a[f]) then a[f] = b[f] end end
end

local function fill(mine, theirs)
    for f, v in pairs(theirs) do
        if mine[f] == nil or mine[f] == "" then mine[f] = copy(v) end
    end
    if mine.encounterCount or theirs.encounterCount then
        mine.encounterCount = math.max(mine.encounterCount or 0, theirs.encounterCount or 0)
    end
    mine.lastSeen = later(mine.lastSeen, theirs.lastSeen)
    mine.count = (mine.count or theirs.count) and math.max(mine.count or 0, theirs.count or 0) or nil
    mine.firstSeen = earlier(mine.firstSeen, theirs.firstSeen)
end

local function blacklistOf(entries, shareable, counted)
    local out = {}
    for _, e in pairs(type(entries) == "table" and entries or {}) do
        local key, x = player(e, counted)
        if key then
            lift(x, shareable)
            local have = out[key]
            if not have then out[key] = x
            else
                local older, newer = have, x
                if (x.addedAt or 0) < (have.addedAt or 0) then older, newer = x, have end
                joinEntries(older, newer)
                out[key] = older
            end
        end
    end
    return out
end

local function rememberOf(entries, counted)
    local out = {}
    for _, e in pairs(type(entries) == "table" and entries or {}) do
        local key, x = player(e, counted)
        if key then out[key] = out[key] and joinRemembered(out[key], x) or x end
    end
    return out
end

local function recentsOf(list)
    local byKey, out = {}, {}
    for _, e in pairs(type(list) == "table" and list or {}) do
        local key, x = player(e)
        if key then
            x.key = nil
            if byKey[key] then joinRecent(byKey[key], x)
            else byKey[key] = x; out[#out + 1] = x end
        end
    end
    return out
end

local function sortRecents(list)
    table.sort(list, function(a, b) return (a.lastSeen or 0) > (b.lastSeen or 0) end)
end

local function mergeRecents(mine, theirs, max)
    local at = {}
    for i, e in ipairs(mine) do at[(Names.Key(e.name, e.realm))] = i end
    for _, x in ipairs(theirs) do
        local i = at[(Names.Key(x.name, x.realm))]
        if i then fill(mine[i], x) else mine[#mine + 1] = x end
    end
    sortRecents(mine)
    for i = #mine, max + 1, -1 do mine[i] = nil end
    return mine
end

local function negate(v) if type(v) == "boolean" then return not v end end
local THEMES = { Nerzors = "nerzors", Midnight = "midnight", ModernBlizz = "blizz",
    ["Forever∞"] = "forever", Forever = "forever", ["Sci-Fi"] = "forever" }
local PAGES = { blacklist = "home", ignore = "ignore", history = "messages", recents = "recents",
    remember_me = "remember", statistics = "stats" }

local function recipients(v)
    if type(v) ~= "table" then return nil end
    local out = {}
    for _, r in ipairs(v) do
        if type(r) == "string" and r ~= "" then out[#out + 1] = r
        elseif type(r) == "table" and str(r.key) and r.enabled ~= false then out[#out + 1] = r.key end
    end
    return out
end

local S = {
    { "warn.group", "core", { "groupWarning", "enabled" } },
    { "warn.popup", "core", { "groupWarning", "popup" } },
    { "warn.chat", "core", { "groupWarning", "chat" } },
    { "warn.sound", "core", { "groupWarning", "sound" } },
    { "warn.soundFile", "core", { "groupWarning", "soundFile" } },
    { "mute.hide", "core", { "filterChat" } },
    { "mute.whisperHint", "core", { "filterChat" } },
    { "mute.new", "core", { "autoMute" } },
    { "requests.trade", "core", { "requestBlock", "trade" } },
    { "requests.party", "core", { "requestBlock", "party" } },
    { "requests.duel", "core", { "requestBlock", "duel" } },
    { "requests.guild", "core", { "requestBlock", "guild" } },
    { "ignore.ask", "core", { "askOnIgnore" } },
    { "ignore.autoImport", "core", { "autoImportIgnore" } },
    { "ignore.autoIgnore", "core", { "autoIgnore" } },
    { "ignore.autoQueue", "core", { "ignoreQueueAuto" } },
    { "look.minimap", "core", { "minimapIcon", "hide" }, negate },
    { "look.scale", "core", { "display", "scale" } },
    { "look.language", "core", { "display", "language" } },
    { "look.startPage", "core", { "display", "defaultTab" }, function(v) return PAGES[v] end },
    { "look.seasonal", "core", { "display", "seasonalDecor" } },
    { "look.theme", "core", { "theme" }, function(v) return THEMES[v] end },
    { "list.class", "core", { "display", "classDisplay" } },
    { "list.iconStyle", "core", { "display", "iconStyle" } },
    { "list.classColor", "core", { "display", "colorNameByClass" } },
    { "list.oneColumn", "core", { "display", "combinedName" } },
    { "list.zone", "core", { "display", "showZoneColumn" } },
    { "list.added", "core", { "display", "showAddedColumn" } },
    { "list.seen", "core", { "display", "showSeenColumn" } },
    { "tooltip.enabled", "core", { "tooltip", "enabled" } },
    { "tooltip.reason", "core", { "tooltip", "showReason" } },
    { "tooltip.notes", "core", { "tooltip", "showNotes" } },
    { "tooltip.zone", "core", { "tooltip", "showZone" } },
    { "tooltip.encounters", "core", { "tooltip", "showEncounters" } },
    { "tooltip.mute", "core", { "tooltip", "showMute" } },
    { "tooltip.pin", "core", { "tooltip", "showPin" } },
    { "data.reasons", "core", { "presetReasons" } },
    { "data.cleanup", "core", { "autoCleanup", "enabled" } },
    { "data.cleanupMonths", "core", { "autoCleanup", "months" } },
    { "data.historySize", "core", { "historySize" } },

    { "words.enabled", "chat", { "enabled" } },
    { "words.mode", "chat", { "mode" } },
    { "words.whole", "chat", { "wholeWord" } },
    { "words.case", "chat", { "caseSensitive" } },
    { "words.list", "chat", { "words" } },
    { "words.whitelist", "chat", { "whitelist" } },
    { "messages.enabled", "chat", { "history", "enabled" } },
    { "messages.days", "chat", { "history", "retentionDays" } },

    { "groupfinder.enabled", "groupFinder", { "enabled" } },
    { "groupfinder.flagResults", "groupFinder", { "flagSearchResults" } },
    { "groupfinder.warnApply", "groupFinder", { "warnBeforeApply" } },
    { "groupfinder.warnApplicant", "groupFinder", { "warnOnApplicant" } },
    { "groupfinder.flagRemembered", "groupFinder", { "flagRemembered" } },

    { "remember.tooltip", "remember", { "showTooltip" } },
    { "remember.askMplus", "remember", { "promptOnMplus" } },
    { "remember.askLeave", "remember", { "promptOnLeave" } },
    { "remember.askMateLeave", "remember", { "promptOnMemberLeave" } },
    { "remember.askInRaid", "remember", { "promptInRaid" } },
    { "remember.rating", "remember", { "defaultRating" } },
    { "recents.scope", "recents", { "scope" } },
    { "recents.max", "recents", { "maxEntries" } },

    { "sync.enabled", "sync", { "enabled" } },
    { "sync.from", "sync", { "acceptFrom" } },
    { "sync.preview", "sync", { "autoShow" } },
    { "sync.announce", "sync", { "announceSend" } },
    { "sync.shareNew", "sync", { "defaultShareable" } },
    { "sync.exportShared", "sync", { "exportSharedOnly" } },
    { "sync.debug", "sync", { "debug" } },
    { "sync.auto", "sync", { "autoSync" } },
    { "sync.autoTo", "sync", { "autoSyncMode" } },
    { "sync.autoWho", "sync", { "autoSyncRecipients" }, recipients },
}
for channel in pairs(V3.DEFAULTS) do
    local c = channel:match("^words%.channel%.(.+)$")
    if c then S[#S + 1] = { channel, "chat", { "channels", c } } end
end
Takeover.SETTINGS = {}
for i, s in ipairs(S) do Takeover.SETTINGS[i] = { id = s[1], from = s[2], path = s[3], map = s[4] } end

local function at(t, path)
    for _, k in ipairs(path) do
        if type(t) ~= "table" then return nil end
        t = t[k]
    end
    return t
end

local function equal(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function settingsOf(tables)
    local out = {}
    for _, s in ipairs(Takeover.SETTINGS) do
        local v = at(tables[s.from], s.path)
        if s.map and v ~= nil then v = s.map(v) end
        local d = V3.DEFAULTS[s.id]
        if v ~= nil and d ~= nil and type(v) == type(d) and not equal(v, d) then out[s.id] = copy(v) end
    end
    return out
end

local function tables()
    local db = G("NBKDB")
    local core = db and type(db.settings) == "table" and db.settings or {}

    if core.notifyOnGroup ~= nil and at(core, { "groupWarning", "enabled" }) == nil then
        core = copy(core)
        core.groupWarning = type(core.groupWarning) == "table" and core.groupWarning or {}
        core.groupWarning.enabled = core.notifyOnGroup and true or false
    end
    local remember, recents = G("NerzorsBlacklistKeeperRememberMeDB"), G("NerzorsBlacklistKeeperRecentsDB")
    return {
        db = db, core = core,
        chat = G("NerzorsBlacklistKeeperChatFiltersDB"),
        groupFinder = G("NerzorsBlacklistKeeperGroupFinderDB") or (type(core.lfgWarning) == "table" and core.lfgWarning or nil),
        sync = G("NerzorsBlacklistKeeperSyncDB") or (type(core.sync) == "table" and core.sync or nil),
        rememberDB = remember, remember = remember and remember.settings,
        recentsDB = recents, recents = recents and recents.settings,
        recentsChar = G("NerzorsBlacklistKeeperRecentsCharDB"),
        history = G("NerzorsBlacklistKeeperChatHistoryDB"),
    }
end

local function messagesOf(history, days)
    local out = {}
    if type(history) ~= "table" or type(history.players) ~= "table" then return out end
    local old = (tonumber(history.version) or 1) < 2
    local limit = (tonumber(days) or 0) > 0 and time() - days * DAY or nil
    for _, p in pairs(history.players) do
        local key, x = player(type(p) == "table" and { name = p.name, realm = p.realm } or nil)
        if key and type(p.messages) == "table" then
            local list, last = {}, nil
            for _, m in ipairs(p.messages) do
                if type(m) == "table" and type(m.msg) == "string" and type(m.t) == "number" and (not limit or m.t >= limit) then
                    local same = old and last and last.text == m.msg and last.channel == m.ch and last.name == m.cn
                        and math.abs(last.at - m.t) <= 1
                    if not same then
                        last = { at = m.t, channel = type(m.ch) == "string" and m.ch or "CHANNEL", name = m.cn, text = m.msg }
                        list[#list + 1] = last
                    end
                end
            end
            table.sort(list, function(a, b) return a.at < b.at end)
            while #list > MAX_MESSAGES do table.remove(list, 1) end
            if #list > 0 then
                local have = out[key]
                if have then for _, m in ipairs(list) do have.list[#have.list + 1] = m end
                else out[key] = { name = x.name, realm = x.realm, class = p.class, list = list } end
            end
        end
    end
    return out
end

local function gather()
    local t = tables()
    local db = t.db
    local counted = { oldForever = 0 }

    local shareable = at(db, { "settings", "sync", "defaultShareable" })
    if shareable == nil then shareable = true else shareable = shareable and true or false end

    local got = { counted = counted, settings = settingsOf(t) }
    got.blacklist = blacklistOf(db.entries, shareable, counted)
    got.remember = t.rememberDB and rememberOf(t.rememberDB.entries, counted) or {}
    got.recents = recentsOf(t.recentsDB and t.recentsDB.entries)
    got.recentsChar = t.recentsChar and recentsOf(t.recentsChar.entries) or nil
    got.history = t.history
    got.counters = t.chat and type(t.chat.stats) == "table" and {
        censored = tonumber(t.chat.stats.censored), hidden = tonumber(t.chat.stats.hidden), spared = tonumber(t.chat.stats.whitelisted),
    } or nil

    local function removed(r)
        if type(r) ~= "table" then return nil end
        local key, x = player(r.entry)
        if not key then return nil end
        return { key = key, entry = lift(x, shareable), at = r.at, lifted = r.lifted }
    end
    local h = type(db.history) == "table" and db.history or {}
    got.manual = {}
    for _, r in ipairs(type(h.manual) == "table" and h.manual or {}) do got.manual[#got.manual + 1] = removed(r) end
    if type(h.cleanup) == "table" then
        local run = { source = h.cleanup.source, at = h.cleanup.at, items = {} }
        for _, r in ipairs(type(h.cleanup.items) == "table" and h.cleanup.items or {}) do run.items[#run.items + 1] = removed(r) end
        got.cleanup = run
    end

    got.ignore = { chars = {}, deleted = {}, queue = {} }
    local ig = type(db.ignore) == "table" and db.ignore or {}
    for ck, c in pairs(type(ig.chars) == "table" and ig.chars or {}) do
        if type(ck) == "string" and type(c) == "table" then
            local x = copy(c)
            x.names = {}
            for nk, rec in pairs(type(c.names) == "table" and c.names or {}) do
                if type(rec) == "table" then
                    local key = (str(rec.full) and Names.Key(rec.full)) or (type(nk) == "string" and Names.Key(nk))
                    if key then
                        local have = x.names[key]
                        if have then have.first = earlier(rec.first, have.first) else x.names[key] = copy(rec) end
                    end
                end
            end
            local k = charKey(ck)
            local have = got.ignore.chars[k]
            if have then

                local new, old = have, x
                if (x.scannedAt or 0) > (have.scannedAt or 0) then new, old = x, have end
                new.firstScanAt = earlier(old.firstScanAt, new.firstScanAt)
                for key, rec in pairs(new.names) do
                    if old.names[key] then rec.first = earlier(old.names[key].first, rec.first) end
                end
                got.ignore.chars[k] = new
            else
                got.ignore.chars[k] = x
            end
        end
    end
    for k, when in pairs(type(ig.deleted) == "table" and ig.deleted or {}) do
        local key = type(k) == "string" and Names.Key(k)
        if key and type(when) == "number" then got.ignore.deleted[key] = earlier(when, got.ignore.deleted[key]) end
    end
    for ck, items in pairs(type(ig.queue) == "table" and ig.queue or {}) do
        if type(ck) == "string" and type(items) == "table" then
            local k = charKey(ck)
            got.ignore.queue[k] = got.ignore.queue[k] or {}
            for _, p in pairs(items) do
                if type(p) == "table" and str(p.op) and str(p.name) then
                    local key, name, realm = Names.Key(p.name, p.realm)
                    if key then
                        local x = copy(p)
                        x.name, x.realm = name, realm
                        if forever() and str(x.by) then x.by = bare(x.by) end
                        got.ignore.queue[k][key] = x
                    end
                end
            end
        end
    end

    got.on, got.missing = {}, {}
    for _, s in ipairs(Takeover.SOURCES) do
        got.on[s.key] = wasOn(s)
        if installed(s) and not got.on[s.key] then got.missing[#got.missing + 1] = s.key end
    end
    local minimap = at(t.core, { "minimapIcon", "angle" })
    got.minimap = type(minimap) == "number" and minimap == minimap and minimap or nil
    return got
end

local function store() return V3.db.takeover end
local function chatLoaded() return V3.Messages ~= nil end

local function putMessages(players)
    local all, n = V3.Messages.All(), 0
    for key, p in pairs(players) do
        local have = all[key]
        if not have then
            all[key] = p
        else
            local seen = {}
            for _, m in ipairs(have.list) do seen[m.at .. "\0" .. m.text] = true end
            for _, m in ipairs(p.list) do if not seen[m.at .. "\0" .. m.text] then have.list[#have.list + 1] = m end end
            table.sort(have.list, function(a, b) return a.at < b.at end)
            while #have.list > MAX_MESSAGES do table.remove(have.list, 1) end
            have.class = have.class or p.class
        end
        n = n + 1
    end
    if V3.Changed then V3.Changed("MESSAGES_CHANGED") end
    return n
end

local function putRecentsChar(list)
    local me = Names.PlayerFull()
    if not me or not list then return false end
    local chars = V3.db.recents.chars
    chars[me] = mergeRecents(chars[me] or {}, list, V3.Settings.Get("recents.max"))
    store().chars = store().chars or {}
    store().chars[me] = true
    return true
end

function Takeover.Available() return G("NBKDB") ~= nil end
function Takeover.Done() return V3.db ~= nil and type(V3.db.takeover.at) == "number" end

function Takeover.Preview()
    if not V3.db or not Takeover.Available() then return nil end
    for _, s in ipairs(Takeover.SOURCES) do fetch(s) end
    local ok, got = pcall(gather)
    if not ok then return nil end
    local messages = messagesOf(got.history, got.settings["messages.days"] or V3.Settings.Get("messages.days"))
    local changed = 0
    for id in pairs(got.settings) do if V3.db.settings[id] == nil then changed = changed + 1 end end
    return {
        blacklist = count(got.blacklist), remember = count(got.remember),
        recents = #got.recents + (got.recentsChar and #got.recentsChar or 0),
        messages = count(messages), settings = changed, oldForever = got.counted.oldForever,
        missing = got.missing, chatWaits = next(messages) ~= nil and not chatLoaded() or false,
    }
end

function Takeover.Run()
    if not V3.db then return nil, "closed" end
    if not Takeover.Available() then return nil, "nothing" end
    for _, s in ipairs(Takeover.SOURCES) do fetch(s) end
    local ok, got = pcall(gather)
    if not ok then return nil, tostring(got) end

    local db = V3.db

    NBKBackupDB = { version = db.version, at = time(), db = copy(db), why = "takeover" }

    local settings = 0
    for id, v in pairs(got.settings) do
        if db.settings[id] == nil then db.settings[id] = v; settings = settings + 1 end
    end

    local function into(mine, theirs)
        local n = 0
        for key, x in pairs(theirs) do
            if mine[key] then fill(mine[key], x) else mine[key] = x end
            n = n + 1
        end
        return n
    end
    local blacklist = into(db.blacklist, got.blacklist)
    local remember = into(db.remember, got.remember)

    for key in pairs(db.remember) do if db.blacklist[key] then db.remember[key] = nil end end

    local manual, seen = db.history.manual, {}
    for _, r in ipairs(manual) do seen[r.key .. "\0" .. tostring(r.at)] = true end
    for _, r in ipairs(got.manual) do
        if not seen[r.key .. "\0" .. tostring(r.at)] then manual[#manual + 1] = r end
    end
    table.sort(manual, function(a, b) return (a.at or 0) > (b.at or 0) end)
    for i = #manual, V3.History.Size() + 1, -1 do manual[i] = nil end
    if not db.history.cleanup and got.cleanup then db.history.cleanup = got.cleanup end

    local ig = db.ignore
    for k, c in pairs(got.ignore.chars) do
        local mine = ig.chars[k]
        if not mine then ig.chars[k] = c
        else
            mine.firstScanAt = earlier(c.firstScanAt, mine.firstScanAt)
            for key, rec in pairs(mine.names or {}) do
                if c.names[key] then rec.first = earlier(c.names[key].first, rec.first) end
            end
        end
    end
    for key, when in pairs(got.ignore.deleted) do ig.deleted[key] = earlier(when, ig.deleted[key]) end
    for k, items in pairs(got.ignore.queue) do
        ig.queue[k] = ig.queue[k] or {}
        for key, p in pairs(items) do if not ig.queue[k][key] then ig.queue[k][key] = p end end
    end

    local max = V3.Settings.Get("recents.max")
    mergeRecents(db.recents.account, got.recents, max)
    local recents = #got.recents + (got.recentsChar and #got.recentsChar or 0)

    if got.counters then
        local c = db.chat.counters
        for k, v in pairs(got.counters) do if v and v > 0 and not c[k] then c[k] = v end end
    end

    local tk = store()
    tk.at, tk.from = time(), tonumber(G("NBKDB").version) or 1
    if got.recentsChar then putRecentsChar(got.recentsChar) end
    local players = messagesOf(got.history, V3.Settings.Get("messages.days"))
    local messages = count(players)
    if messages > 0 then
        if chatLoaded() then putMessages(players); tk.messages = nil
        else tk.messages = players end
    end
    if got.minimap and db.state.minimap == nil then db.state.minimap = got.minimap end

    local on = got.on
    for _, m in ipairs(V3.Modules.LIST) do
        local want
        if m.key == "people" then want = on.remember or on.recents else want = on[m.key] end
        V3.Modules.Set(m, want)
    end
    if on.remember or on.recents then
        if db.settings["remember.enabled"] == nil and not on.remember then db.settings["remember.enabled"] = false end
        if db.settings["recents.enabled"] == nil and not on.recents then db.settings["recents.enabled"] = false end
    end
    local stats = Takeover.SOURCES[#Takeover.SOURCES]
    if installed(stats) and not on.stats and db.settings["look.stats"] == nil then db.settings["look.stats"] = false end

    if db.state.intro ~= "done" then db.state.intro = "update" end
    V3.Fire("TAKEOVER_DONE")
    return {
        blacklist = blacklist, remember = remember, recents = recents, messages = messages,
        settings = settings, oldForever = got.counted.oldForever, missing = got.missing,
        chatWaits = tk.messages ~= nil,
    }
end

function Takeover.WakeMissing()
    local list = Takeover.Preview()
    local n = 0
    for _, key in ipairs(list and list.missing or {}) do
        for _, s in ipairs(Takeover.SOURCES) do
            if s.key == key then
                call((C and C.EnableAddOn) or EnableAddOn, s.folder)
                n = n + 1
            end
        end
    end
    return n
end

function Takeover.Catchup()
    if not Takeover.Done() then return end
    local tk = store()
    local me = Names.PlayerFull()
    local mine = G("NerzorsBlacklistKeeperRecentsCharDB")
    if me and mine and not (tk.chars and tk.chars[me]) then putRecentsChar(recentsOf(mine.entries)) end
    if type(tk.messages) == "table" and chatLoaded() then
        putMessages(tk.messages)
        tk.messages = nil
    end
end
V3.AtLogin(function() pcall(Takeover.Catchup) end)
