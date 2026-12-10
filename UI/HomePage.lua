local _, V3 = ...
local ui, Main, Reasons, Blacklist, Group, Search = V3.UI, V3.Main, V3.Reasons, V3.Blacklist, V3.Group, V3.Search

local Home = { MEMBER = {} }
V3.Home = Home

local PAD, MAX, WIDE = 18, 5, 480

local blocks = {}
function Home.AddBlock(b)
    blocks[#blocks + 1] = b
    table.sort(blocks, function(x, y) return x.order < y.order end)
end

local function who(key, e) return { key = key, name = e.name, realm = e.realm, class = e.class } end

local function members()
    if Group.InGroup() then return V3.L["Your group"], Group.IsRaid() and {} or Group.Members() end
    local t = {}
    for _, m in ipairs(Group.Former()) do if not m.wasRaid then t[#t + 1] = m end end
    return V3.L["Your last group"], t
end

Home.AddBlock({ order = 10, make = function()
    local L, rows = V3.L, {}
    local title, list = members()
    for _, m in ipairs(list) do
        local entry = Blacklist.Find(m.key)
        local row = { who = who(m.key, m) }
        if entry then
            row.info = entry.reason and entry.reason ~= "" and L["Blacklist"] .. ": " .. Reasons.Text(entry.reason) or L["Blacklist"]
            row.color = "danger"
        else
            row.buttons = { { L["Blacklist"], function() V3.AddPlayer(row.who) end } }
        end
        for _, fn in ipairs(Home.MEMBER) do
            local ok, err = pcall(fn, row, m)
            if not ok then V3.Error(err) end
        end
        rows[#rows + 1] = row
    end
    return title, rows
end })

local function newest(sort, field)
    local rows = {}
    for _, item in ipairs(Search.List(Blacklist.All(), "", { sort = sort, desc = true, filter = function(e) return e[field] ~= nil end })) do
        if #rows == MAX then break end
        rows[#rows + 1] = { who = who(item.key, item.entry), info = V3.FormatDate(item.entry[field]) }
    end
    return rows
end
Home.AddBlock({ order = 20, half = true, make = function() return V3.L["New on the blacklist"], newest("added", "addedAt") end })
Home.AddBlock({ order = 30, half = true, make = function() return V3.L["Last seen again"], newest("seen", "lastSeen") end })

local function make(parent)
    local L = V3.L
    local v = CreateFrame("Frame", nil, parent)
    v.title = ui:Text(v, L["Start"], 19, "text"); v.title:SetPoint("TOPLEFT", PAD, -12)
    v.scroll = ui:Scroll(v)
    v.scroll:SetPoint("TOPLEFT", PAD, -46); v.scroll:SetPoint("BOTTOMRIGHT", -PAD - 14, 8)
    v.heads, v.rows = {}, {}
    v.none = ui:Text(v, L["Good to have you here. Add a player to begin."], 13, "muted", "CENTER"); v.none:SetPoint("CENTER", 0, 16)
    v.add = ui:Button(v, { text = L["Add player"], style = "pri", height = 30, onClick = function() V3.AddPlayer({}) end })
    v.add:SetPoint("CENTER", 0, -20)

    function v:Open() self.scroll:Top() end
    function v:Draw(width)
        local c, heads, used = self.scroll.child, 0, 0
        width = width - 2 * PAD - 14
        c:SetWidth(width)

        local function block(b, x, y, w)
            heads = heads + 1
            local head = self.heads[heads] or ui:Text(c, "", 14, "accent")
            self.heads[heads] = head
            head:SetText(b.title); head:ClearAllPoints(); head:SetPoint("TOPLEFT", x, -y); head:Show()
            y = y + 24
            for _, o in ipairs(b.rows) do
                used = used + 1
                local r = self.rows[used] or V3.SmallRow(c)
                self.rows[used] = r
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", x, -y); r:SetWidth(w)
                r:Set(o, w)
                r:Show()
                y = y + V3.SMALL_ROW
            end
            return y + 14
        end

        local shown = {}
        for _, b in ipairs(blocks) do
            local ok, title, rows = pcall(b.make)
            if not ok then V3.Error(title)
            elseif #rows > 0 then shown[#shown + 1] = { half = b.half, title = title, rows = rows } end
        end
        local y, i = 0, 1
        while shown[i] do
            local a, b = shown[i], shown[i + 1]
            if a.half and b and b.half and width >= WIDE then
                local w = (width - 20) / 2
                y = math.max(block(a, 0, y, w), block(b, w + 20, y, w))
                i = i + 2
            else
                y = block(a, 0, y, width)
                i = i + 1
            end
        end
        for k = heads + 1, #self.heads do self.heads[k]:Hide() end
        for k = used + 1, #self.rows do self.rows[k]:Hide() end
        self.scroll:Fit(y)
        self.none:SetShown(#shown == 0)
        self.add:SetShown(#shown == 0)
    end
    return v
end

Main.AddPage({ key = "home", order = 10, name = "Start", icon = "nav-home", make = make })
