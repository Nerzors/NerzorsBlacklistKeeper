local _, V3 = ...

local Schema = {}
V3.Schema = Schema

Schema.VERSION = 2

Schema.STEPS = {

    [1] = function() end,
}

local BLACKLIST = {
    name = "string!", realm = "string", class = "string", role = "string",
    reason = "string", notes = "string", zone = "string",
    addedAt = "number", addedBy = "string", lastSeen = "number", encounterCount = "number",
    mute = "boolean", shareable = "boolean", pinned = "boolean", ignoredByNBK = "boolean",
    guid = "string", formerNames = "string",
    source = "string",
}
Schema.BLACKLIST = BLACKLIST
local REMEMBER = {
    name = "string!", realm = "string", class = "string", role = "string",
    rating = "number", notes = "string", zone = "string", run = "string",
    addedAt = "number", addedBy = "string",
    guid = "string", formerNames = "string",
}

local GUILD = {
    name = "string!", realm = "string", reason = "string", notes = "string",
    addedAt = "number", addedBy = "string", lastSeen = "number", encounterCount = "number",
    shareable = "boolean",
}
Schema.GUILD = GUILD
local RECENT = {
    name = "string!", realm = "string", class = "string", zone = "string",
    count = "number", firstSeen = "number", lastSeen = "number",
}
local REMOVED = { key = "string!", entry = { need = BLACKLIST }, at = "number", lifted = "boolean" }
local RUN = { source = "string", at = "number", items = { list = REMOVED } }
local CHARACTER = {
    firstScanAt = "number", scannedAt = "number", class = "string",
    names = { map = { first = "number", full = "string", noBlacklist = "boolean" } },
}
local PLANNED = {
    op = "string!", name = "string!", realm = "string", at = "number", by = "string",
    triedAt = "number",
}

Schema.SECTIONS = {
    settings  = { map = "any" },
    state     = { map = "any" },
    blacklist = { map = BLACKLIST },
    history   = { manual = { list = REMOVED }, cleanup = RUN },
    ignore    = {
        chars   = { map = CHARACTER },
        deleted = { map = "number" },
        queue   = { map = { map = PLANNED } },
    },
    remember  = { map = REMEMBER },
    guilds    = { map = GUILD },
    recents   = { account = { list = RECENT }, chars = { map = { list = RECENT } } },
    chat      = { counters = { map = "number" } },
    external  = { map = { may = "boolean", last = { at = "number", keys = { list = "string" } } } },
    takeover  = { map = "any" },
}

Schema.MAX_BROKEN = 50
