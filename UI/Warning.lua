local _, V3 = ...
local ui, Names, Classes, Reasons, Blacklist, Group = V3.UI, V3.Names, V3.Classes, V3.Reasons, V3.Blacklist, V3.Group

V3.SOUNDS = { "WaterDrop", "AirHorn", "BananaPeelSlip", "BikeHorn", "BoxingArenaSound", "boepboep", "metalgearPing" }

local known = {}
for _, name in ipairs(V3.SOUNDS) do known[name] = true end

function V3.PlaySound(name, fallback)
    if not known[name] then name = fallback end
    if not name or not PlaySoundFile then return end
    PlaySoundFile("Interface\\AddOns\\" .. V3.name .. "\\Media\\Sounds\\" .. name .. ".ogg", "Master")
end

local MAX = 6
local ALERT = "|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:18:18|t "

local open, waiting = {}, {}

local function add(list, key)
    for _, k in ipairs(list) do if k == key then return end end
    list[#list + 1] = key
end

local function reason(entry)
    local L = V3.L
    return entry.reason and entry.reason ~= "" and Reasons.Text(entry.reason) or L["no reason logged"]
end

local function shown(entry)
    local text = Names.Display(entry.name, entry.realm, Classes.Hex(entry.class))
    if entry.guild then text = text .. " " .. V3.L["of the guild <%s>"]:format(V3.Guilds.Text(entry.guild)) end
    return text
end

local function maybeOther(entry)
    if not V3.Guids.Other((Names.Key(entry.name, entry.realm))) then return "" end
    return "\n" .. V3.L["Maybe another character with this name."]
end

function V3.WarningText(entries)
    local L, lines = V3.L, {}
    local n = #entries > MAX and MAX - 1 or #entries
    for i = 1, n do lines[i] = shown(entries[i]) .. "\n" .. L["Reason"] .. ": " .. reason(entries[i]) .. maybeOther(entries[i]) end
    if #entries > n then lines[n + 1] = L["and %d more"]:format(#entries - n) end
    return L["In your group"],
        ALERT .. (#entries == 1 and L["A player from your blacklist:"] or L["%d players from your blacklist:"]:format(#entries))
            .. "\n\n" .. table.concat(lines, "\n\n"),
        L["Open list"], L["Close"]
end

local function show(keys)
    for _, key in ipairs(keys) do add(open, key) end
    local entries = {}
    for _, key in ipairs(open) do
        local entry = V3.WarnEntry(key)
        if entry then entries[#entries + 1] = entry end
    end
    if #entries == 0 then return end
    local list = open
    local title, text, yes, no = V3.WarningText(entries)
    ui:Confirm({
        id = "groupWarning",
        title = title,
        text = text,
        yes = yes,
        onYes = function()
            open = {}
            local first = V3.WarnEntry(list[1])
            if first and first.guild and V3.OpenGuild then V3.OpenGuild(first.guild) else V3.OpenPlayer(list[1]) end
        end,
        no = no,
        onNo = function() open = {} end,

        enter = V3.Settings.Get("warn.popupEnter") and "no" or false,
    })
    open = list
end

local function later(test)
    if InCombatLockdown() then return end
    local keys = {}
    for _, key in ipairs(waiting) do if test or Group.Find(key) then keys[#keys + 1] = key end end
    waiting = {}
    if #keys > 0 then show(keys) end
end

V3.On("GROUP_WARNING", function(list, test)
    local L, S = V3.L, V3.Settings
    if S.Get("warn.chat") then
        for _, w in ipairs(list) do
            V3.Print("|cffff6666" .. L["Group warning: %s is on your blacklist - %s"]:format(shown(w.entry), reason(w.entry)) .. "|r"
                .. (V3.Guids.Other(w.key) and " " .. L["Maybe another character with this name."] or ""))
        end
    end
    if S.Get("warn.sound") then V3.PlaySound(S.Get("warn.soundFile"), "AirHorn") end
    if S.Get("warn.popup") then
        for _, w in ipairs(list) do add(waiting, w.key) end
        later(test)
    end
end)

V3.On("GROUP_LEFT", function() waiting = {} end)
V3.WhenAwake(function() V3.OnGame("PLAYER_REGEN_ENABLED", function() later() end) end)
