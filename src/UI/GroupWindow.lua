local _, ns = ...

local Theme = ns.Theme
local WIDTH = 460
local PADDING = 14
local ROWS_TOP = 92
local ROW_HEIGHT = 40
local ROW_GAP = 6
local LABEL_WIDTH = 80
local ICON_SIZE = 28

-- Sets which cooldowns are used together. Every boss in the profile shares the groups.
function ns.NewGroupWindow(plans, onChange)
    local window = Theme.Window("RaidNotesGroups", "Cooldown groups", WIDTH, 300)
    window:SetPoint("CENTER")

    local hint = Theme.Text(window, 11, Theme.colors.muted,
        "Every boss uses these groups. Drag an icon to another group, or to\nNew group to split it off. Right-click one you added to remove it.")
    hint:SetSpacing(3)
    hint:SetPoint("TOPLEFT", PADDING, -48)

    local rows = {}

    local function PlaceRow(row, index)
        local top = -ROWS_TOP - (index - 1) * (ROW_HEIGHT + ROW_GAP)
        row:SetPoint("TOPLEFT", PADDING, top)
        row:SetPoint("TOPRIGHT", -PADDING, top)
    end

    local function NewRow(text)
        local row = Theme.Panel(window)
        row:SetHeight(ROW_HEIGHT)
        row.label = Theme.Text(row, 12, Theme.colors.muted, text)
        row.label:SetPoint("LEFT", 12, 0)
        row.icons = {}
        return row
    end

    local newGroup = NewRow("New group: drop an icon here to split it off")

    local function TakeCooldown()
        local cooldown = ns.Compat.GetCursorCooldown()
        if not (cooldown and cooldown.cooldown) then return end
        ClearCursor()
        -- Your trinkets are always listed, and only count on bosses you pick them for
        if not (cooldown.item and ns.Compat.IsTrinket(cooldown.item)) then plans:AddCooldown(cooldown) end
        onChange()
    end

    local addButton = Theme.Button(window, "Drop a spell or consumable here to add it", 1, TakeCooldown)
    addButton:SetScript("OnReceiveDrag", TakeCooldown)
    addButton.label:SetTextColor(unpack(Theme.colors.muted))

    local function DropIcon(icon)
        icon:StopMovingOrSizing()

        if newGroup:IsMouseOver() then
            plans:MoveToNewGroup(icon.cooldown)
        else
            for _, row in ipairs(rows) do
                if row:IsShown() and row:IsMouseOver() then
                    plans:MoveToGroup(icon.cooldown, row.group.key)
                    break
                end
            end
        end

        onChange()
    end

    local function RemoveIcon(icon, button)
        if button ~= "RightButton" then return end
        plans:RemoveCooldown(icon.cooldown)
        onChange()
    end

    local function GetIcon(row, index)
        if not row.icons[index] then
            local icon = Theme.Icon(row, ICON_SIZE)
            icon:SetMovable(true)
            icon:RegisterForDrag("LeftButton")
            icon:SetScript("OnDragStart", icon.StartMoving)
            icon:SetScript("OnDragStop", DropIcon)
            icon:SetScript("OnClick", RemoveIcon)
            row.icons[index] = icon
        end
        return row.icons[index]
    end

    function window:Render()
        local groups = plans:GetAllGroups()

        for index, group in ipairs(groups) do
            local row = rows[index] or NewRow()
            rows[index] = row
            PlaceRow(row, index)
            row.group = group
            row.label:SetText(group.label)
            row:Show()

            local step = math.min(ICON_SIZE + 6, (WIDTH - 2 * PADDING - LABEL_WIDTH - 6) / #group.cooldowns)
            for slot, cooldown in ipairs(group.cooldowns) do
                local icon = GetIcon(row, slot)
                icon:ClearAllPoints()
                icon:SetPoint("LEFT", row, "LEFT", LABEL_WIDTH + (slot - 1) * step, 0)
                icon:SetCooldown(cooldown)
                icon:Show()
            end
            for slot = #group.cooldowns + 1, #row.icons do row.icons[slot]:Hide() end
        end
        for index = #groups + 1, #rows do rows[index]:Hide() end

        PlaceRow(newGroup, #groups + 1)
        local bottom = ROWS_TOP + (#groups + 1) * (ROW_HEIGHT + ROW_GAP)
        addButton:SetPoint("TOPLEFT", PADDING, -bottom)
        addButton:SetPoint("TOPRIGHT", -PADDING, -bottom)
        self:SetHeight(bottom + 24 + PADDING)
    end

    window:SetScript("OnShow", window.Render)
    window.rows, window.newGroup, window.addButton = rows, newGroup, addButton
    return window
end
