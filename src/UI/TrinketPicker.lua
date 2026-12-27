local _, ns = ...

local Theme = ns.Theme
local WIDTH = 300
local ROW_HEIGHT = 26
local ICON_SIZE = 20

-- Opens under a trinket slot while the mouse is over it, with the player's own trinkets
function ns.NewTrinketPicker(parent, onPick)
    local picker = Theme.Panel(parent)
    picker:SetWidth(WIDTH)
    picker:SetFrameStrata("DIALOG")
    picker:SetClampedToScreen(true)
    picker:EnableMouse(true)
    picker:Hide()

    local empty = Theme.Text(picker, 11, Theme.colors.muted, "No trinkets worn or in your bags")
    empty:SetPoint("TOPLEFT", 10, -8)

    local rows = {}

    local function GetRow(index)
        if rows[index] then return rows[index] end

        local row
        row = Theme.Row(picker, ROW_HEIGHT, function()
            picker:Hide()
            GameTooltip:Hide()
            onPick(picker.slot, row.trinket)
        end)
        row:SetPoint("TOPLEFT", 1, -(index - 1) * ROW_HEIGHT - 1)
        row:SetPoint("TOPRIGHT", -1, -(index - 1) * ROW_HEIGHT - 1)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(ICON_SIZE, ICON_SIZE)
        row.icon:SetPoint("LEFT", 8, 0)
        row.label:SetPoint("LEFT", 36, 0)
        row:SetScript("OnEnter", function() ns.Compat.ShowTooltip(row, row.trinket) end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[index] = row
        return row
    end

    function picker:Open(slot, anchor, boss, selected)
        self.slot, self.anchor = slot, anchor

        local choices = ns.RankTrinkets(ns.Compat.GetOwnedTrinkets(), boss.mobType)
        for index, choice in ipairs(choices) do
            local row = GetRow(index)
            local color = choice.fit < 0 and Theme.colors.disabled or Theme.colors.text
            row.trinket = choice.trinket
            row.label:SetText(ns.Compat.GetItemName(choice.trinket.item) or "Loading...")
            row.label:SetTextColor(unpack(color))
            row.note:SetText(choice.note)
            row.note:SetTextColor(unpack(choice.fit > 0 and Theme.colors.accent or Theme.colors.muted))
            row:SetSelected(selected ~= nil and selected.item == choice.trinket.item)
            Theme.SetCooldownIcon(row.icon, choice.trinket)
            row:Show()
        end
        for index = #choices + 1, #rows do rows[index]:Hide() end

        empty:SetShown(#choices == 0)
        self:SetHeight(math.max(1, #choices) * ROW_HEIGHT + 2)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
        self:Show()
    end

    picker:SetScript("OnUpdate", function()
        if not picker:IsMouseOver() and not picker.anchor:IsMouseOver() then picker:Hide() end
    end)

    picker.rows = rows
    return picker
end
