local _, V3 = ...
local ui, Exchange = V3.UI, V3.Exchange

local Win = { tab = "export", mode = "merge" }
V3.ExchangeWindow = Win

local WIDTH, HEIGHT, PAD, TOP = 640, 540, 26, 96
local WAIT = 0.15
local MODES = {
    { "merge", "Add new only", "Players already on your list stay as they are." },
    { "overwrite", "Add and update", "Known players get what the text has; what it doesn't have stays." },
    { "replace", "Replace my list", "Afterwards your list is exactly the text. Who is not in it can be restored in the history." },
}
local WHY = {
    ["no header"] = "This is not a list of NBK.",
    damaged = "The text is damaged. Copy it again, all of it.",
    newer = "This list comes from a newer NBK. Update NBK first.",
}

local f

local function leaving(parsed)
    local keys, n = {}, 0
    for _, e in ipairs(parsed.entries) do keys[e.key] = true end
    for key in pairs(Exchange.Get(parsed.list).entries({})) do if not keys[key] then n = n + 1 end end
    return n
end

function Win:Read()
    local L = V3.L
    local parsed, why, which = Exchange.Parse(f.paste:Get())
    self.parsed = parsed and #parsed.entries > 0 and parsed or nil
    local text, key = "", "text"
    if parsed and #parsed.entries == 0 then
        text, key = L["No player in it."], "danger"
    elseif parsed then
        local c, spec = Exchange.Classify(parsed), Exchange.Get(parsed.list)
        text = L[spec.unit == "guilds" and "%s: %d guilds, %d new, %d already on your list." or "%s: %d players, %d new, %d already on your list."]
            :format(L[spec.label], c.total, c.new, c.known)
        if parsed.skipped > 0 then text = text .. " " .. L["Lines that could not be read: %d"]:format(parsed.skipped) end
        self.leaving = leaving(parsed)
    elseif why == "unknown list" and which == "ignore" then
        text, key = L["This is an ignore list. Importing it needs the module \"Ignore manager\"."], "danger"
    elseif why ~= "empty" then
        text, key = why == "unknown list" and L["NBK does not know the list \"%s\"."]:format(which) or L[WHY[why]], "danger"
    end
    f.preview:SetText(text)
    ui:Paint(f.preview, "text", key)
    self:Draw()
end

local seq = 0
local function later()
    seq = seq + 1
    local mine = seq
    C_Timer.After(WAIT, function() if mine == seq and f:IsShown() then Win:Read() end end)
end

local function apply()
    local L, parsed = V3.L, Win.parsed
    local counts = Exchange.Apply(parsed, Win.mode)
    Win.parsed = nil
    f.paste:Set("")
    f.preview:SetText(L["Done: %d new, %d updated, %d skipped, %d removed."]:format(counts.added, counts.overwritten, counts.skipped, counts.removed))
    ui:Paint(f.preview, "text", "accent")
    Win:Draw()
end

local function import()
    local L, parsed = V3.L, Win.parsed
    if not parsed then return end
    local own = Exchange.Get(parsed.list).importer
    if own then
        f:Hide()
        return own(parsed)
    end
    if Win.mode ~= "replace" then return apply() end
    ui:Confirm({
        id = "importReplace", title = L["Replace my list"], danger = true, yes = L["Replace"], no = L["Cancel"],
        text = L["Replace your list with the %d players of the text? Entries removed: %d. You can restore them in the history."]:format(#parsed.entries, Win.leaving),
        onYes = apply,
    })
end

local function build()
    local L = V3.L
    f = ui:Window({ name = "Exchange", title = L["Export / Import"], width = WIDTH, height = HEIGHT, key = "exchange",
        draw = function() Win:Draw() end })
    f:Place("CENTER", 0, 40)
    f.tabs = {}
    for i, t in ipairs({ { "export", "Export" }, { "import", "Import" } }) do
        f.tabs[i] = ui:Button(f, { text = L[t[2]], style = "chip", onClick = function() Win:Open(t[1], Win.keys, Win.list, Win.o) end })
        f.tabs[i].key = t[1]
    end
    f.tabs[1]:SetPoint("TOPLEFT", PAD, -56)
    f.tabs[2]:SetPoint("LEFT", f.tabs[1], "RIGHT", 6, 0)
    f.info = ui:Text(f, "", 13, "muted")
    f.info:SetPoint("TOPLEFT", PAD, -TOP)
    f.whole = ui:Link(f, { text = L["Export the whole list"], onClick = function() Win:Open("export", nil, Win.list, Win.o) end })
    f.whole:SetPoint("LEFT", f.info, "RIGHT", 10, 0)

    f.out = ui:Input(f, { multi = true, max = 0, height = 10, onEscape = function() f:Hide(); return true end,
        onText = function() f.out:Set(f.text); f.out.edit:HighlightText() end })
    f.out:SetPoint("TOPLEFT", PAD, -TOP - 24); f.out:SetPoint("BOTTOMRIGHT", -PAD, 50)
    f.copy = ui:Text(f, L["Press Ctrl+C to copy, Esc to close."], 12, "muted")
    f.copy:SetPoint("BOTTOMLEFT", PAD, 22)

    f.paste = ui:Input(f, { multi = true, max = 0, height = 170, hint = L["Paste the text here (Ctrl+V)."], onText = later,
        onEscape = function() f:Hide(); return true end })
    f.paste:SetPoint("TOPLEFT", PAD, -TOP - 24); f.paste:SetPoint("TOPRIGHT", -PAD, -TOP - 24)
    f.preview = ui:Text(f, "", 13, "text")
    f.preview:SetPoint("TOPLEFT", f.paste, "BOTTOMLEFT", 0, -10); f.preview:SetWidth(WIDTH - 2 * PAD)
    f.modes = {}
    for i, m in ipairs(MODES) do
        f.modes[i] = ui:Button(f, { text = L[m[2]], style = "chip", onClick = function() Win.mode = m[1]; Win:Draw() end })
        f.modes[i].mode = m
    end
    f.explain = ui:Text(f, "", 12, "muted"); f.explain:SetWidth(WIDTH - 2 * PAD)
    f.import = ui:Button(f, { text = L["Import"], style = "pri", onClick = import })
    f.importDanger = ui:Button(f, { text = L["Replace"], style = "danger", onClick = import })
    f.import:SetPoint("BOTTOMRIGHT", -PAD, 18); f.importDanger:SetPoint("BOTTOMRIGHT", -PAD, 18)
    Win.frame = f
end

function Win:Open(tab, keys, list, o)
    if not f then build() end
    self.tab, self.keys, self.list, self.o = tab or self.tab, keys, list or "blacklist", o
    if self.tab == "export" then
        local only
        if keys then
            only = {}
            for _, key in ipairs(keys) do only[key] = true end
        end
        local text, n = Exchange.Export({ keys = only, list = self.list, from = o and o.from,
            sharedOnly = V3.Sync ~= nil and V3.Settings.Get("sync.exportShared") or nil })
        self.text, self.count = text, n
        f.text = text
    end
    f:Show()
    self:Draw()
    if self.tab == "export" then
        f.out:Set(f.text)
        f.out.edit:SetFocus()
        f.out.edit:HighlightText()
    else
        if o and o.text then
            f.paste:Set(o.text)
            self:Read()
        end
        f.paste.edit:SetFocus()
    end
end

function Win:Draw()
    if not f or not f:IsShown() then return end
    local L, export = V3.L, self.tab == "export"
    for _, t in ipairs(f.tabs) do t:Select(t.key == self.tab) end
    f.out:SetShown(export); f.copy:SetShown(export)
    f.whole:SetShown(export and self.keys ~= nil)
    for _, x in ipairs({ f.paste, f.preview, f.explain }) do x:SetShown(not export) end
    if export then
        local spec = Exchange.Get(self.list)
        local title, guilds = self.o and self.o.title or L[spec.label], spec.unit == "guilds"
        f.info:SetText(self.keys and L[guilds and "Selection: %d guilds, %d characters" or "Selection: %d players, %d characters"]:format(self.count, #self.text)
            or self.list ~= "blacklist" and L[guilds and "%s: %d guilds, %d characters" or "%s: %d players, %d characters"]:format(title, self.count, #self.text)
            or L["Your blacklist: %d players, %d characters"]:format(self.count, #self.text))
        for _, b in ipairs(f.modes) do b:Hide() end
        f.import:Hide(); f.importDanger:Hide()
        return
    end
    local sender = self.o and self.o.sender
    f.info:SetText(sender and L["%s shared this with you. Nothing changes before you click."]:format(sender)
        or L["Paste a list someone exported with NBK. Nothing changes before you click."])
    local y = TOP + 24 + 170 + 10 + math.ceil(ui:TextHeight(f.preview)) + 14
    local x = PAD

    local spec = self.parsed and Exchange.Get(self.parsed.list)
    local history = not spec or spec.retain ~= nil
    local own = spec and spec.importer ~= nil
    if not history and self.mode == "replace" then self.mode = "merge" end
    f.explain:SetShown(not own)
    f.import:Label(own and L["Choose characters..."] or L["Import"])
    for _, b in ipairs(f.modes) do
        local on = not own and (history or b.mode[1] ~= "replace")
        b:SetShown(on)
        if on then
            b:Select(b.mode[1] == self.mode)
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y)
            x = x + b:GetWidth() + 6
        end
    end
    f.explain:SetText(L[MODES[1][3]])
    for _, m in ipairs(MODES) do if m[1] == self.mode then f.explain:SetText(L[m[3]]) end end
    f.explain:ClearAllPoints(); f.explain:SetPoint("TOPLEFT", PAD, -y - 34)
    local replace = self.mode == "replace"
    f.import:SetShown(not replace); f.importDanger:SetShown(replace)
    f.import:Usable(self.parsed ~= nil); f.importDanger:Usable(self.parsed ~= nil)
end
