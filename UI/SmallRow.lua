local _, V3 = ...
local ui, Main, Actions = V3.UI, V3.Main, V3.Actions

V3.SMALL_ROW = 30

function V3.SmallRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(V3.SMALL_ROW - 2)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.bg = ui:Fill(r, "BACKGROUND", "panel"); r.bg:SetAllPoints()
    r.mark = ui:Line(r, nil, "accent", 3, true); r.mark:SetPoint("TOPLEFT"); r.mark:SetPoint("BOTTOMLEFT")
    r.class = V3.ClassIcon(r, 18); r.class:SetPoint("LEFT", 8, 0)
    r.name = ui:Text(r, "", 13, "text"); r.name:SetWordWrap(false)
    r.info = ui:Text(r, "", 12, "muted", "RIGHT"); r.info:SetWordWrap(false)
    r.badges, r.buttons = {}, {}
    function r:Look()
        local on = self.o ~= nil and Main.selected == self.o.who.key
        ui:Paint(self.bg, "fill", (self.over or on) and "hover" or "panel")
        self.mark:SetShown(on)
    end
    r:SetScript("OnEnter", function(s) s.over = true; s:Look() end)
    r:SetScript("OnLeave", function(s) s.over = false; s:Look() end)
    r:SetScript("OnHide", function(s) s.over = false end)
    r:SetScript("OnClick", function(s, mouse)
        ui:CloseMenu()
        local who = s.o.who
        if mouse == "RightButton" then Actions.Menu(who.key, who) else Main:Select(who.key, who) end
    end)

    function r:Set(o, width)
        self.o = o
        local right = -8
        local function place(list, i, item, make, fill)
            local b = list[i]
            if item and not b then b = make(i); list[i] = b end
            if not b then return end
            b:SetShown(item ~= nil)
            if not item then return end
            fill(b)
            b:ClearAllPoints(); b:SetPoint("RIGHT", right, 0)
            right = right - b:GetWidth() - 6
        end
        for i = math.max(#self.buttons, #(o.buttons or {})), 1, -1 do
            local q = o.buttons and o.buttons[i]
            place(self.buttons, i, q, function(k)
                return ui:Button(self, { text = "", height = 22, onClick = function() self.o.buttons[k][2]() end })
            end, function(b) b:Label(q[1]) end)
        end
        for i = math.max(#self.badges, #(o.badges or {})), 1, -1 do
            local m = o.badges and o.badges[i]
            place(self.badges, i, m, function() return ui:Badge(self) end, function(b) b:Set(m[1], m[2]) end)
        end
        local x = 10
        if V3.Settings.Get("list.class") == "icon" then
            if self.class:Class(o.who.class) then x = 31 end
        else
            self.class:Hide()
        end
        local room = width - x + right
        self.name:ClearAllPoints(); self.name:SetPoint("LEFT", x, 0)
        self.name:SetText(Actions.Name(o.who))
        self.name:SetWidth(0)
        local info = o.info or ""
        local w = math.min(math.ceil(ui:TextWidth(self.name)) + 1, info ~= "" and room * 0.62 or room)
        self.name:SetWidth(math.max(20, w))
        self.info:SetText(info)
        ui:Paint(self.info, "text", o.color or "muted")
        self.info:ClearAllPoints(); self.info:SetPoint("RIGHT", right - 2, 0)
        self.info:SetWidth(math.max(10, room - w - 10))
        self.over = self:IsMouseOver() and true or false
        self:Look()
    end
    return r
end
