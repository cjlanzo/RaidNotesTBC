local _, ns = ...

local Theme = {}
ns.Theme = Theme

Theme.colors = {
    window = { 0.055, 0.065, 0.085, 0.97 },
    panel = { 0.085, 0.10, 0.13, 1 },
    field = { 0.035, 0.042, 0.055, 1 },
    border = { 0.17, 0.20, 0.25, 1 },
    hover = { 1, 1, 1, 0.05 },
    accent = { 0.25, 0.82, 0.71, 1 },
    accentDim = { 0.25, 0.82, 0.71, 0.14 },
    accentLine = { 0.25, 0.82, 0.71, 0.5 },
    trash = { 0.95, 0.70, 0.32, 1 },
    danger = { 0.93, 0.36, 0.36, 1 },
    text = { 0.91, 0.93, 0.95, 1 },
    muted = { 0.52, 0.57, 0.64, 1 },
    disabled = { 0.30, 0.34, 0.39, 1 },
}

local WHITE = "Interface\\Buttons\\WHITE8X8"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"
local ARROW_ROTATION = { right = 0, up = math.pi / 2, left = math.pi, down = -math.pi / 2 }

function Theme.Fill(frame, color, layer)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetTexture(WHITE)
    texture:SetVertexColor(unpack(color))
    texture:SetAllPoints()
    return texture
end

function Theme.Dot(frame, size, color)
    local dot = frame:CreateTexture(nil, "ARTWORK")
    dot:SetTexture(CIRCLE)
    dot:SetVertexColor(unpack(color))
    dot:SetSize(size, size)
    return dot
end

function Theme.Border(frame, color)
    local edges = {}

    for _, edge in ipairs({
        { "TOPLEFT", "TOPRIGHT", "SetHeight" },
        { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
        { "TOPLEFT", "BOTTOMLEFT", "SetWidth" },
        { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" },
    }) do
        local line = frame:CreateTexture(nil, "BORDER")
        line:SetTexture(WHITE)
        line:SetVertexColor(unpack(color or Theme.colors.border))
        line:SetPoint(edge[1])
        line:SetPoint(edge[2])
        line[edge[3]](line, 1)
        table.insert(edges, line)
    end

    return edges
end

function Theme.Tint(textures, color)
    for _, texture in ipairs(textures) do texture:SetVertexColor(unpack(color)) end
end

function Theme.Text(parent, size, color, text)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFont(STANDARD_TEXT_FONT, size, "")
    label:SetTextColor(unpack(color or Theme.colors.text))
    label:SetJustifyH("LEFT")
    label:SetText(text or "")
    return label
end

function Theme.Panel(parent, color)
    local panel = CreateFrame("Frame", nil, parent)
    Theme.Fill(panel, color or Theme.colors.panel)
    panel.edges = Theme.Border(panel)
    return panel
end

local function AddHover(button)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetTexture(WHITE)
    hover:SetVertexColor(unpack(Theme.colors.hover))
    hover:SetAllPoints()
end

function Theme.Button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 24)
    Theme.Fill(button, Theme.colors.panel)
    local edges = Theme.Border(button)
    AddHover(button)

    button.label = Theme.Text(button, 12, Theme.colors.text, text)
    button.label:SetPoint("CENTER")
    button:SetScript("OnClick", onClick)

    function button:SetUsable(usable)
        self:SetEnabled(usable)
        self.label:SetTextColor(unpack(usable and Theme.colors.text or Theme.colors.disabled))
    end

    function button:SetSelected(selected)
        self.selected = selected
        self.fill = self.fill or Theme.Fill(self, Theme.colors.accentDim, "BORDER")
        self.fill:SetShown(selected)
        Theme.Tint(edges, selected and Theme.colors.accent or Theme.colors.border)
        self.label:SetTextColor(unpack(selected and Theme.colors.accent or Theme.colors.muted))
    end

    return button
end

function Theme.ArrowButton(parent, direction, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(22, 22)
    AddHover(button)

    local arrow = button:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture(ARROW)
    arrow:SetDesaturated(true)
    arrow:SetVertexColor(unpack(Theme.colors.text))
    arrow:SetSize(14, 14)
    arrow:SetPoint("CENTER")
    arrow:SetRotation(ARROW_ROTATION[direction])
    button:SetScript("OnClick", onClick)

    function button:SetUsable(usable)
        self:SetEnabled(usable)
        arrow:SetVertexColor(unpack(usable and Theme.colors.text or Theme.colors.disabled))
    end

    return button
end

-- A sidebar row: accent strip when selected, text on the left, note on the right
function Theme.Row(parent, height, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(height)
    AddHover(row)

    row.fill = Theme.Fill(row, Theme.colors.accentDim)
    row.strip = row:CreateTexture(nil, "ARTWORK")
    row.strip:SetTexture(WHITE)
    row.strip:SetVertexColor(unpack(Theme.colors.accent))
    row.strip:SetPoint("TOPLEFT")
    row.strip:SetPoint("BOTTOMLEFT")
    row.strip:SetWidth(2)

    row.note = Theme.Text(row, 10, Theme.colors.muted)
    row.note:SetPoint("RIGHT", -8, 0)
    row.label = Theme.Text(row, 12)
    row.label:SetPoint("LEFT", 12, 0)
    row.label:SetPoint("RIGHT", row.note, "LEFT", -6, 0)
    row.label:SetWordWrap(false)
    row:SetScript("OnClick", onClick)

    function row:SetSelected(selected)
        self.fill:SetShown(selected)
        self.strip:SetShown(selected)
    end

    return row
end

-- A mouse wheel scroll area with a thin bar that only shows when needed
function Theme.Scroll(parent, content)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)

    local thumb = parent:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(WHITE)
    thumb:SetVertexColor(unpack(Theme.colors.border))
    thumb:SetWidth(3)

    local function UpdateThumb()
        local range, height = scroll:GetVerticalScrollRange(), scroll:GetHeight()
        thumb:SetShown(range > 0.5)
        if range <= 0.5 then return end

        local size = math.max(20, height * height / (height + range))
        thumb:SetHeight(size)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 6, -(height - size) * scroll:GetVerticalScroll() / range)
    end

    function scroll:ScrollTo(offset)
        self:SetVerticalScroll(math.max(0, math.min(offset, self:GetVerticalScrollRange())))
        UpdateThumb()
    end

    scroll:SetScript("OnMouseWheel", function(self, delta) self:ScrollTo(self:GetVerticalScroll() - delta * 36) end)
    scroll:SetScript("OnScrollRangeChanged", function(self) self:ScrollTo(self:GetVerticalScroll()) end)
    scroll:SetScript("OnSizeChanged", function(_, width)
        content:SetWidth(width)
        UpdateThumb()
    end)

    return scroll
end

function Theme.TextArea(parent, onTyped)
    local area = Theme.Panel(parent, Theme.colors.field)

    local edit = CreateFrame("EditBox", nil, area)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFont(STANDARD_TEXT_FONT, 13, "")
    edit:SetTextColor(unpack(Theme.colors.text))
    edit:SetSpacing(3)
    edit:SetWidth(100)

    local scroll = Theme.Scroll(area, edit)
    scroll:SetPoint("TOPLEFT", 10, -8)
    scroll:SetPoint("BOTTOMRIGHT", -12, 8)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", function() edit:SetFocus() end)

    edit:SetScript("OnEscapePressed", edit.ClearFocus)
    edit:SetScript("OnTextChanged", function(self, typed)
        if typed then onTyped(self:GetText()) end
    end)
    edit:SetScript("OnCursorChanged", function(_, _, y, _, height)
        local top, offset, visible = -y, scroll:GetVerticalScroll(), scroll:GetHeight()
        if top < offset then
            scroll:ScrollTo(top)
        elseif top + height > offset + visible then
            scroll:ScrollTo(top + height - visible)
        end
    end)

    edit:SetScript("OnEditFocusGained", function() Theme.Tint(area.edges, Theme.colors.accent) end)
    edit:SetScript("OnEditFocusLost", function() Theme.Tint(area.edges, Theme.colors.border) end)

    function area:SetText(text)
        edit:SetText(text)
        scroll:SetVerticalScroll(0)
    end

    area.edit = edit
    return area
end

-- A one-line text field
function Theme.Input(parent, width, onTyped)
    local input = CreateFrame("EditBox", nil, parent)
    input:SetSize(width, 24)
    input:SetAutoFocus(false)
    input:SetFont(STANDARD_TEXT_FONT, 12, "")
    input:SetTextColor(unpack(Theme.colors.text))
    input:SetTextInsets(8, 8, 0, 0)
    Theme.Fill(input, Theme.colors.field)
    local edges = Theme.Border(input)

    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnEnterPressed", input.ClearFocus)
    input:SetScript("OnEditFocusGained", function() Theme.Tint(edges, Theme.colors.accent) end)
    input:SetScript("OnEditFocusLost", function() Theme.Tint(edges, Theme.colors.border) end)
    input:SetScript("OnTextChanged", function(self, typed)
        if typed then onTyped(self:GetText()) end
    end)

    return input
end

function Theme.SetCooldownIcon(texture, cooldown)
    texture:SetTexture(ns.Compat.GetIcon(cooldown))
    texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
end

-- A spell or item icon with its tooltip
function Theme.Icon(parent, size)
    local icon = CreateFrame("Button", nil, parent)
    icon:SetSize(size, size)
    icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Theme.Fill(icon, Theme.colors.field)
    local edges = Theme.Border(icon)

    local texture = icon:CreateTexture(nil, "ARTWORK")
    texture:SetPoint("TOPLEFT", 1, -1)
    texture:SetPoint("BOTTOMRIGHT", -1, 1)

    function icon:SetCooldown(cooldown)
        self.cooldown = cooldown
        texture:SetShown(cooldown ~= nil)
        if cooldown then Theme.SetCooldownIcon(texture, cooldown) end
    end

    function icon:SetSelected(selected)
        self.selected = selected
        texture:SetAlpha(selected and 1 or 0.35)
        Theme.Tint(edges, selected and Theme.colors.accent or Theme.colors.border)
    end

    function icon:ShowTooltip()
        if self.cooldown then ns.Compat.ShowTooltip(self, self.cooldown) end
    end

    icon:SetScript("OnEnter", icon.ShowTooltip)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)

    return icon
end

-- A window that can be dragged by its title bar
function Theme.Window(name, title, width, height)
    local window = CreateFrame("Frame", name, UIParent)
    window:SetSize(width, height)
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:Hide()
    Theme.Fill(window, Theme.colors.window)
    Theme.Border(window)

    -- Lets Escape close it
    table.insert(UISpecialFrames, name)

    local bar = CreateFrame("Frame", nil, window)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(40)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() window:StartMoving() end)
    bar:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
    window.bar = bar

    local accent = bar:CreateTexture(nil, "ARTWORK")
    accent:SetTexture(WHITE)
    accent:SetVertexColor(unpack(Theme.colors.accent))
    accent:SetSize(3, 16)
    accent:SetPoint("LEFT", 14, 0)

    window.title = Theme.Text(bar, 15, Theme.colors.text, title)
    window.title:SetPoint("LEFT", accent, "RIGHT", 9, 0)

    window.close = Theme.Button(bar, "x", 24, function() window:Hide() end)
    window.close:SetPoint("RIGHT", -10, 0)

    return window
end
