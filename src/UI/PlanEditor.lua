local _, ns = ...

local Theme = ns.Theme
local ROW_HEIGHT = 58
local LINE_HEIGHT = 27
local BANES_TOP = 66
local BANES_HEIGHT = 44
local LABEL_WIDTH = 60
local ICONS_WIDTH = 120
local ICON_SIZE = 26
local MODES_LEFT = LABEL_WIDTH + ICONS_WIDTH + 8

local BANE_NOTES = {
    auto = "Doom while it has time to land before the kill, then Agony.",
    doom = "Doom for the whole fight.",
    agony = "Agony for the whole fight.",
    skip = "Banes stay off the notes.",
    custom = "Each bane with its time, such as: agony, 0:30 doom",
}
local NO_LENGTH_NOTE = "Set a fight length to plan banes."

-- The part of the journal that sets a boss's trinkets, potion, banes and cooldowns
function ns.NewPlanEditor(parent, plans, onChange, onEditGroups)
    local editor = CreateFrame("Frame", nil, parent)
    local rowsTop = 90 + (plans.hasBanes and BANES_HEIGHT or 0)
    editor:SetHeight(rowsTop)

    local function Changed()
        editor:Render(editor.boss)
        onChange()
    end

    local mobType = Theme.Text(editor, 12, Theme.colors.muted)
    mobType:SetPoint("TOPLEFT", 0, -4)

    local length = Theme.Input(editor, 60, function(text)
        local seconds = ns.ParseTime(text)
        if not seconds and text ~= "" then return end
        plans:SetLength(editor.boss, seconds)
        editor:RenderBanes()
        onChange()
    end)
    length:SetPoint("TOPRIGHT", 0, 0)
    local lengthLabel = Theme.Text(editor, 11, Theme.colors.muted, "Fight length")
    lengthLabel:SetPoint("RIGHT", length, "LEFT", -8, 0)

    local trinketLabel = Theme.Text(editor, 11, Theme.colors.accent, "TRINKETS")
    trinketLabel:SetPoint("TOPLEFT", 0, -40)

    local slots = {}
    local picker = ns.NewTrinketPicker(editor, function(slot, trinket)
        plans:SetTrinket(editor.boss, slot, trinket)
        Changed()
    end)

    for slot = 1, 2 do
        local icon = Theme.Icon(editor, ICON_SIZE)
        icon:SetPoint("TOPLEFT", 70 + (slot - 1) * (ICON_SIZE + 6), -33)

        local function Take()
            local trinket = ns.Compat.GetCursorCooldown()
            if not (trinket and trinket.item) then return end
            ClearCursor()
            plans:SetTrinket(editor.boss, slot, trinket)
            Changed()
        end

        icon:SetScript("OnReceiveDrag", Take)
        icon:SetScript("OnClick", function(_, button)
            if button ~= "RightButton" then return Take() end
            plans:SetTrinket(editor.boss, slot, nil)
            Changed()
        end)

        icon:SetScript("OnEnter", function(self)
            self:ShowTooltip()
            picker:Open(slot, icon, editor.boss, plans:GetTrinket(editor.boss, slot))
        end)
        slots[slot] = icon
    end

    local potions = {}
    for kind, offset in pairs({ damage = -(ICON_SIZE + 6), health = 0 }) do
        local icon = Theme.Icon(editor, ICON_SIZE)
        icon:SetPoint("TOPRIGHT", offset, -33)
        icon:SetCooldown(plans:GetPotions()[kind])
        icon:SetScript("OnClick", function()
            plans:SetHealthPotion(editor.boss, kind == "health")
            Changed()
        end)
        potions[kind] = icon
    end
    local potionLabel = Theme.Text(editor, 11, Theme.colors.accent, "POTION")
    potionLabel:SetPoint("RIGHT", potions.damage, "LEFT", -8, 0)

    local banes = CreateFrame("Frame", nil, editor)
    banes:SetPoint("TOPLEFT", 0, -BANES_TOP)
    banes:SetPoint("TOPRIGHT", 0, -BANES_TOP)
    banes:SetHeight(BANES_HEIGHT)
    banes:SetShown(plans.hasBanes)
    banes.modes = {}
    banes.note = Theme.Text(banes, 10, Theme.colors.muted)
    banes.note:SetPoint("TOPLEFT", 70, -28)
    local baneLabel = Theme.Text(banes, 11, Theme.colors.accent, "BANE")
    baneLabel:SetPoint("TOPLEFT", 0, -7)

    local function AddBaneMode(mode, text, left, width)
        banes.modes[mode] = Theme.Button(banes, text, width, function()
            local done = plans:SetBaneMode(editor.boss, mode)
            Changed()
            if not done then banes.input:SetFocus() end
        end)
        banes.modes[mode]:SetPoint("TOPLEFT", left, 0)
    end

    AddBaneMode("auto", "Auto", 70, 44)
    AddBaneMode("doom", "Doom", 118, 46)
    AddBaneMode("agony", "Agony", 168, 52)
    AddBaneMode("skip", "Skip", 224, 46)
    AddBaneMode("custom", "Custom", 274, 58)
    banes.input = Theme.Input(banes, 182, function(text)
        plans:TypeBanes(editor.boss, text)
        editor:RenderBanes()
        onChange()
    end)
    banes.input:SetPoint("TOPLEFT", 334, 0)

    function editor:RenderBanes()
        local selected = plans:GetBaneMode(self.boss)
        for mode, button in pairs(banes.modes) do button:SetSelected(mode == selected) end
        banes.note:SetText(selected == "auto" and not plans:GetLength(self.boss) and NO_LENGTH_NOTE or BANE_NOTES[selected])
    end

    local hint = Theme.Text(editor, 10, Theme.colors.muted,
        "Click when to use each group. You can pick more than one. Click again to turn one off.")
    hint:SetPoint("TOPLEFT", 0, 18 - rowsTop)

    local rows = {}

    local editGroups = Theme.Button(editor, "Edit cooldown groups", 160, onEditGroups)

    local function GetRow(index)
        if rows[index] then return rows[index] end

        local row = CreateFrame("Frame", nil, editor)
        row:SetHeight(ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 0, -rowsTop - (index - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", 0, -rowsTop - (index - 1) * ROW_HEIGHT)
        row.icons = {}
        row.label = Theme.Text(row, 12, Theme.colors.muted)
        row.label:SetPoint("TOPLEFT", 0, -6)
        row.modes, row.inputs = {}, {}

        local function AddMode(mode, text, left, top, width, inputWidth)
            row.modes[mode] = Theme.Button(row, text, width, function()
                local done = plans:ToggleMode(editor.boss, row.group, mode)
                Changed()
                if not done then row.inputs[mode]:SetFocus() end
            end)
            row.modes[mode]:SetPoint("TOPLEFT", MODES_LEFT + left, -top)
            if not inputWidth then return end

            row.inputs[mode] = Theme.Input(row, inputWidth, function(typed)
                plans:TypeMode(editor.boss, row.group, mode, typed)
                editor:RenderModes(row)
                onChange()
            end)
            row.inputs[mode]:SetPoint("TOPLEFT", MODES_LEFT + left + width + 2, -top)
        end

        AddMode("pull", "Pull", 0, 0, 44)
        AddMode("cooldown", "On CD", 48, 0, 52)
        AddMode("health", "%", 104, 0, 28, 72)
        AddMode("time", "Time", 210, 0, 42, 74)
        AddMode("text", "Custom", 0, LINE_HEIGHT, 58, 218)
        AddMode("skip", "Skip", 282, LINE_HEIGHT, 46)
        rows[index] = row
        return row
    end

    local function GetIcon(row, index)
        if not row.icons[index] then
            row.icons[index] = Theme.Icon(row, ICON_SIZE)
        end
        return row.icons[index]
    end

    function editor:RenderModes(row)
        local modes = plans:GetModes(self.boss, row.group)
        for mode, button in pairs(row.modes) do button:SetSelected(modes[mode] ~= nil) end
        return modes
    end

    function editor:Render(boss)
        self.boss = boss
        picker:Hide()
        mobType:SetText(boss.mobType or "")

        local seconds = plans:GetLength(boss)
        length:SetText(seconds and ns.FormatTime(seconds) or "")
        for slot, icon in ipairs(slots) do icon:SetCooldown(plans:GetTrinket(boss, slot)) end
        potions.health:SetSelected(plans:UsesHealthPotion(boss))
        potions.damage:SetSelected(not plans:UsesHealthPotion(boss))
        banes.input:SetText(plans:GetBaneText(boss) or "")
        self:RenderBanes()

        local groups = plans:GetGroups(boss)
        for index, group in ipairs(groups) do
            local row = GetRow(index)
            row.group = group
            row.label:SetText(group.label)
            local modes = self:RenderModes(row)
            for mode, input in pairs(row.inputs) do
                input:SetText(modes[mode] or plans:GetDraft(boss, group, mode) or "")
            end
            row:Show()

            local step = math.min(ICON_SIZE + 4, ICONS_WIDTH / #group.cooldowns)
            for position, cooldown in ipairs(group.cooldowns) do
                local icon = GetIcon(row, position)
                icon:ClearAllPoints()
                icon:SetPoint("TOPLEFT", row, "TOPLEFT", LABEL_WIDTH + (position - 1) * step, 0)
                icon:SetCooldown(cooldown)
                icon:Show()
            end
            for position = #group.cooldowns + 1, #row.icons do row.icons[position]:Hide() end
        end
        for index = #groups + 1, #rows do rows[index]:Hide() end

        local bottom = rowsTop + #groups * ROW_HEIGHT
        editGroups:SetPoint("TOPLEFT", 0, -bottom - 2)
        self:SetHeight(bottom + 26)
    end

    editor.slots, editor.rows, editor.editGroups = slots, rows, editGroups
    editor.potions, editor.length, editor.picker, editor.banes = potions, length, picker, banes
    return editor
end
