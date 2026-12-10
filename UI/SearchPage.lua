local _, V3 = ...
local ui, Main, Card, Search, Reasons = V3.UI, V3.Main, V3.Card, V3.Search, V3.Reasons

local PAD = 18

local function make(parent)
    local L = V3.L
    local v = CreateFrame("Frame", nil, parent)
    v.hits = {}
    v.title = ui:Text(v, "", 19, "text"); v.title:SetPoint("TOPLEFT", PAD, -12)
    v.where = ui:Text(v, L["in all lists"], 13, "muted"); v.where:SetPoint("BOTTOMLEFT", v.title, "BOTTOMRIGHT", 8, 1)
    v.list = ui:List(v, { rowHeight = V3.SMALL_ROW, make = V3.SmallRow, fill = function(r, hit)
        local reason = hit.entry and hit.entry.reason or ""
        r:Set({ who = hit.who, info = Reasons.Text(reason), badges = Card.Badges(hit.who) }, r:GetWidth())
    end })
    v.list:SetPoint("TOPLEFT", PAD, -46); v.list:SetPoint("BOTTOMRIGHT", -PAD, 8)
    v.none = ui:Text(v, L["No player found."], 13, "muted", "CENTER"); v.none:SetPoint("CENTER", 0, 16)
    v.add = ui:Button(v, { text = "", style = "pri", height = 30, onClick = function() V3.AddPlayer({ name = Main.query }) end })
    v.add:SetPoint("CENTER", 0, -20)

    function v:Draw()
        local same = self.query == Main.query
        if not same or self.dirty then
            self.hits, self.query, self.dirty = Search.All(Main.query), Main.query, false
        end
        local n = #self.hits
        self.title:SetText(n == 1 and L["1 hit"] or L["%d hits"]:format(n))
        self.list:SetShown(n > 0)
        self.list:Set(self.hits, same)
        self.none:SetShown(n == 0)
        self.add:SetShown(n == 0)
        self.add:Label(L["Add \"%s\""]:format(Main.query))
    end

    function v:Enter()
        local first = self.hits[1]
        if first then Main:Select(first.who.key, first.who) end
    end
    for _, event in ipairs({ "BLACKLIST_CHANGED", "IGNORE_CHANGED" }) do V3.On(event, function() v.dirty = true end) end
    return v
end

Main.AddPage({ key = "search", order = 1000, name = "Search", nav = false, make = make })
