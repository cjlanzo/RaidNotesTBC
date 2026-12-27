local _, ns = ...

local Theme = ns.Theme
local WIDTH = 240
local ROW_HEIGHT = 24

-- Switches between profiles, and copies, renames or deletes the active one
function ns.NewProfileMenu(parent, profiles, onSwitch)
    local menu = Theme.Panel(parent)
    menu:SetWidth(WIDTH)
    menu:SetFrameStrata("DIALOG")
    menu:EnableMouse(true)
    menu:Hide()

    local rows, buttons = {}, {}
    local confirming = false

    local function TypedName() return menu.name:GetText():match("^%s*(.-)%s*$") end

    local function UpdateButtons()
        local canUse = profiles:CanUseName(TypedName())
        buttons.copy:SetUsable(canUse)
        buttons.rename:SetUsable(canUse)
        buttons.delete:SetUsable(#profiles:Names() > 1)
        buttons.delete.label:SetText(confirming and "Sure?" or "Delete")
    end

    local function Finish()
        menu:Hide()
        onSwitch()
    end

    menu.name = Theme.Input(menu, WIDTH - 16, function()
        confirming = false
        UpdateButtons()
    end)
    menu.name:SetPoint("BOTTOMLEFT", 8, 38)

    local function AddButton(name, text, offset, action)
        buttons[name] = Theme.Button(menu, text, 72, action)
        buttons[name]:SetPoint("BOTTOMLEFT", 8 + offset * 76, 8)
    end

    AddButton("copy", "Copy as", 0, function()
        profiles:CopyActive(TypedName())
        Finish()
    end)
    AddButton("rename", "Rename", 1, function()
        profiles:RenameActive(TypedName())
        Finish()
    end)
    AddButton("delete", "Delete", 2, function()
        if not confirming then
            confirming = true
            return UpdateButtons()
        end
        profiles:DeleteActive()
        Finish()
    end)

    local function Render()
        local names = profiles:Names()
        confirming = false

        for index, name in ipairs(names) do
            if not rows[index] then
                local row
                row = Theme.Row(menu, ROW_HEIGHT, function()
                    profiles:Switch(row.name)
                    Finish()
                end)
                row:SetPoint("TOPLEFT", 1, -(index - 1) * ROW_HEIGHT - 1)
                row:SetPoint("TOPRIGHT", -1, -(index - 1) * ROW_HEIGHT - 1)
                rows[index] = row
            end
            rows[index].name = name
            rows[index].label:SetText(name)
            rows[index]:SetSelected(name == profiles:ActiveName())
            rows[index]:Show()
        end
        for index = #names + 1, #rows do rows[index]:Hide() end

        menu:SetHeight(#names * ROW_HEIGHT + 74)
        menu.name:SetText(profiles:ActiveName())
        UpdateButtons()
    end

    menu:SetScript("OnShow", Render)
    menu.rows, menu.buttons = rows, buttons
    return menu
end
