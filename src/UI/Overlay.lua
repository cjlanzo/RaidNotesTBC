local _, ns = ...

local Theme = ns.Theme
local PADDING = 12
local HEADER_HEIGHT = 46
local ARROWS_WIDTH = 58
local DETAIL_HEIGHT = 25
local ICON_SIZE = 24
local ICON_STEP = 27
local ROW_GAP = 6
local EVENT_GAP = 8
local DOT_SIZE = 7

-- The notes shown while raiding. Clicks pass through it, except on the arrows,
-- until the journal unlocks it for moving and resizing.
function ns.NewOverlay(position, onStep)
    local overlay = CreateFrame("Frame", nil, UIParent)
    overlay:SetSize(position.width, position.height)
    overlay:SetPoint(position.point, position.xOfs, position.yOfs)
    overlay:SetFrameStrata("MEDIUM")
    overlay:SetMovable(true)
    overlay:SetResizable(true)
    overlay:SetResizeBounds(220, 120)
    overlay:SetClampedToScreen(true)
    overlay:RegisterForDrag("LeftButton")
    overlay:Hide()

    local function SavePosition()
        overlay:StopMovingOrSizing()
        local point, _, _, x, y = overlay:GetPoint()
        position.point, position.xOfs, position.yOfs = point, x, y
        position.width, position.height = overlay:GetSize()
    end

    overlay:SetScript("OnDragStart", overlay.StartMoving)
    overlay:SetScript("OnDragStop", SavePosition)

    -- Shrinks to fit the notes; the frame around it is the largest it can be
    local panel = CreateFrame("Frame", nil, overlay)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("TOPRIGHT")
    panel:SetClipsChildren(true)
    local fill = Theme.Fill(panel, Theme.colors.window)
    fill:SetAlpha(0.82)
    local edges = Theme.Border(panel)

    local raidName = Theme.Text(panel, 10, Theme.colors.accent)
    raidName:SetPoint("TOPLEFT", PADDING, -9)

    local nextButton = Theme.ArrowButton(panel, "right", function() onStep(1) end)
    nextButton:SetPoint("TOPRIGHT", -6, -12)
    local previousButton = Theme.ArrowButton(panel, "left", function() onStep(-1) end)
    previousButton:SetPoint("RIGHT", nextButton, "LEFT", -2, 0)

    local bossName = Theme.Text(panel, 16)
    bossName:SetPoint("TOPLEFT", PADDING, -22)
    bossName:SetPoint("TOPRIGHT", -ARROWS_WIDTH, -22)
    bossName:SetWordWrap(false)

    local detail = Theme.Text(panel, 11, Theme.colors.muted)
    detail:SetPoint("TOPLEFT", PADDING, -47)

    -- Only child frames get clipped, not text on the panel itself
    local content = CreateFrame("Frame", nil, panel)
    content:SetAllPoints()

    local function Section(title, color)
        local label = Theme.Text(content, 10, color, title)
        local body = Theme.Text(content, 13)
        body:SetSpacing(3)
        body:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -5)
        return { label = label, body = body }
    end

    local sections = {
        trash = Section("TRASH BEFORE", Theme.colors.trash),
        boss = Section("BOSS", Theme.colors.accent),
    }

    local function Divider()
        local line = Theme.Fill(content, Theme.colors.border, "ARTWORK")
        line:ClearAllPoints()
        line:SetHeight(1)
        return line
    end

    local divider, equipDivider = Divider(), Divider()

    local function PlaceDivider(line, height)
        line:SetPoint("TOPLEFT", PADDING, -height)
        line:SetPoint("TOPRIGHT", -PADDING, -height)
        return height + ROW_GAP + 3
    end

    local rail = Theme.Fill(content, Theme.colors.accentLine, "BORDER")
    rail:ClearAllPoints()
    rail:SetWidth(1)

    local planRows = {}
    local planRowCount = 0

    local function SetPlan(plan)
        planRowCount = #plan

        for index, planned in ipairs(plan) do
            local row = planRows[index]
            if not row then
                row = {
                    icons = {},
                    text = Theme.Text(content, 13),
                    when = Theme.Text(content, 12, Theme.colors.accent),
                    dot = Theme.Dot(content, DOT_SIZE, Theme.colors.accent),
                }
                row.text:SetSpacing(3)
                planRows[index] = row
            end

            row.cooldowns, row.equip = planned.cooldowns, planned.equip == true
            row.event = not planned.equip and not planned.muted
            row.when:SetText(planned.when or "")
            row.text:SetText(planned.text)
            row.text:SetTextColor(unpack(planned.muted and Theme.colors.muted or Theme.colors.text))
            for slot, cooldown in ipairs(row.cooldowns) do
                row.icons[slot] = row.icons[slot] or content:CreateTexture(nil, "ARTWORK")
                row.icons[slot]:SetSize(ICON_SIZE, ICON_SIZE)
                Theme.SetCooldownIcon(row.icons[slot], cooldown)
            end
        end
    end

    -- Everything after the equip row hangs off a timeline: the time, a dot, the icons, then the text
    local function LayoutPlan(height)
        local whenWidth = 0
        for index = 1, planRowCount do whenWidth = math.max(whenWidth, math.ceil(planRows[index].when:GetStringWidth())) end
        local dotLeft = PADDING + (whenWidth > 0 and whenWidth + 7 or 0)
        local firstDot, lastDot

        divider:SetShown(planRowCount > 0)
        if planRowCount > 0 then height = PlaceDivider(divider, height) end
        equipDivider:SetShown(planRowCount > 1 and planRows[1].equip)

        for index, row in ipairs(planRows) do
            local shown = index <= planRowCount
            local iconLeft = row.equip and PADDING or dotLeft + DOT_SIZE + 9
            local textLeft = iconLeft + #row.cooldowns * ICON_STEP + 4

            row.text:SetShown(shown)
            row.when:SetShown(shown)
            row.dot:SetShown(shown and row.event)
            for slot, icon in ipairs(row.icons) do icon:SetShown(shown and slot <= #row.cooldowns) end

            if shown then
                row.text:SetWidth(overlay:GetWidth() - textLeft - PADDING)
                local textHeight = row.text:GetStringHeight()
                local rowHeight = math.max(ICON_SIZE, textHeight)
                local middle = height + rowHeight / 2

                row.text:SetPoint("TOPLEFT", textLeft, -height - (rowHeight - textHeight) / 2)
                row.when:SetPoint("RIGHT", content, "TOPLEFT", PADDING + whenWidth, -middle)
                row.dot:SetPoint("CENTER", content, "TOPLEFT", dotLeft + DOT_SIZE / 2, -middle)
                for slot, icon in ipairs(row.icons) do
                    icon:SetPoint("TOPLEFT", iconLeft + (slot - 1) * ICON_STEP, -middle + ICON_SIZE / 2)
                end
                if row.event then firstDot, lastDot = firstDot or middle, middle end

                height = height + rowHeight + EVENT_GAP
                if row.equip and planRowCount > 1 then height = PlaceDivider(equipDivider, height) end
            end
        end

        rail:SetShown(firstDot ~= lastDot)
        if firstDot ~= lastDot then
            rail:SetPoint("TOP", content, "TOPLEFT", dotLeft + DOT_SIZE / 2, -firstDot)
            rail:SetHeight(lastDot - firstDot)
        end

        return planRowCount > 0 and height + PADDING - EVENT_GAP or height
    end

    local grip = CreateFrame("Button", nil, overlay)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(panel:GetFrameLevel() + 5)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function() overlay:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", SavePosition)

    local unlocked = false

    local function Layout()
        local height = HEADER_HEIGHT + ((detail:GetText() or "") ~= "" and DETAIL_HEIGHT or 0)

        for _, field in ipairs({ "trash", "boss" }) do
            if field == "boss" then height = LayoutPlan(height) end
            local section = sections[field]
            local shown = (section.body:GetText() or "") ~= ""
            section.label:SetShown(shown)
            section.body:SetShown(shown)

            if shown then
                section.label:SetPoint("TOPLEFT", PADDING, -height)
                section.body:SetWidth(overlay:GetWidth() - 2 * PADDING)
                height = height + section.label:GetStringHeight() + 5 + section.body:GetStringHeight() + PADDING
            end
        end

        panel:SetHeight(unlocked and overlay:GetHeight() or math.min(height, overlay:GetHeight()))
    end

    overlay:SetScript("OnSizeChanged", Layout)

    function overlay:SetUnlocked(value)
        unlocked = value
        self:EnableMouse(value)
        grip:SetShown(value)
        Theme.Tint(edges, value and Theme.colors.accent or Theme.colors.border)
        Layout()
    end

    -- view: { raid, status, title, color, detail, notes, plan, canStep }
    function overlay:Render(view)
        self:SetShown(view ~= nil)
        if not view then return end

        raidName:SetText(view.raid.name:upper() .. (view.status and "  -  " .. view.status or ""))
        bossName:SetText(view.title)
        bossName:SetTextColor(unpack(view.color or Theme.colors.text))
        detail:SetText(view.detail or "")
        SetPlan(view.plan or {})
        previousButton:SetShown(view.canStep)
        nextButton:SetShown(view.canStep)
        sections.trash.body:SetText(view.notes and view.notes.trash or "")
        sections.boss.body:SetText(view.notes and view.notes.boss or "")
        Layout()
    end

    overlay:SetUnlocked(false)
    overlay.planRows, overlay.equipDivider, overlay.rail = planRows, equipDivider, rail
    return overlay
end
