local _, ns = ...

local Theme = ns.Theme
local PADDING = 12
local HEADER_HEIGHT = 46
local ARROWS_WIDTH = 58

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
        local height = HEADER_HEIGHT

        for _, field in ipairs({ "trash", "boss" }) do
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

    -- view: { raid, status, title, color, notes, canStep }
    function overlay:Render(view)
        self:SetShown(view ~= nil)
        if not view then return end

        raidName:SetText(view.raid.name:upper() .. (view.status and "  -  " .. view.status or ""))
        bossName:SetText(view.title)
        bossName:SetTextColor(unpack(view.color or Theme.colors.text))
        previousButton:SetShown(view.canStep)
        nextButton:SetShown(view.canStep)
        sections.trash.body:SetText(view.notes and view.notes.trash or "")
        sections.boss.body:SetText(view.notes and view.notes.boss or "")
        Layout()
    end

    overlay:SetUnlocked(false)
    return overlay
end
