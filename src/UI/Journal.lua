local _, ns = ...

local Theme = ns.Theme
local ROW_HEIGHT = 24
local SIDEBAR_WIDTH = 250
local WIDTH = 820
local CONTENT_LEFT = SIDEBAR_WIDTH + 28

-- options: raidSet, notes, plans, profiles, onChange(), onTest(raid), onImport(), onExport(), onEditGroups()
function ns.NewJournal(options)
    local journal = Theme.Window("RaidNotesJournal", "Raid Notes", WIDTH, 740)
    journal:SetPoint("CENTER")

    local notes = options.notes

    local sidebar = Theme.Panel(journal)
    sidebar:SetPoint("TOPLEFT", 12, -44)
    sidebar:SetPoint("BOTTOMLEFT", 12, 12)
    sidebar:SetWidth(SIDEBAR_WIDTH)

    local list = CreateFrame("Frame", nil, sidebar)
    list:SetSize(SIDEBAR_WIDTH - 14, 1)
    local scroll = Theme.Scroll(sidebar, list)
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -10, 4)

    local raidName = Theme.Text(journal, 11, Theme.colors.accent)
    raidName:SetPoint("TOPLEFT", CONTENT_LEFT, -48)
    local bossName = Theme.Text(journal, 20)
    bossName:SetPoint("TOPLEFT", CONTENT_LEFT, -64)
    bossName:SetPoint("TOPRIGHT", -170, -64)

    local later = Theme.ArrowButton(journal, "down", function() journal:Move(1) end)
    later:SetPoint("TOPRIGHT", -14, -56)
    local earlier = Theme.ArrowButton(journal, "up", function() journal:Move(-1) end)
    earlier:SetPoint("RIGHT", later, "LEFT", -4, 0)
    local position = Theme.Text(journal, 11, Theme.colors.muted)
    position:SetPoint("RIGHT", earlier, "LEFT", -8, 0)
    bossName:SetWordWrap(false)

    local planEditor = ns.NewPlanEditor(journal, options.plans, function()
        journal:RenderList()
        options.onChange()
    end, options.onEditGroups)
    planEditor:SetPoint("TOPLEFT", CONTENT_LEFT, -94)
    planEditor:SetPoint("TOPRIGHT", -14, -94)

    local function Field(field, title, color)
        local label = Theme.Text(journal, 11, color, title)
        local area = Theme.TextArea(journal, function(text)
            notes:Set(journal.boss, field, text)
            journal:RenderList()
            options.onChange()
        end)
        area:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)
        return { label = label, area = area }
    end

    local trash = Field("trash", "TRASH BEFORE THIS BOSS", Theme.colors.trash)
    trash.label:SetPoint("TOPLEFT", planEditor, "BOTTOMLEFT", 0, -14)
    trash.area:SetSize(WIDTH - CONTENT_LEFT - 14, 80)

    local boss = Field("boss", "BOSS", Theme.colors.accent)
    boss.label:SetPoint("TOPLEFT", trash.area, "BOTTOMLEFT", 0, -14)
    boss.area:SetPoint("BOTTOMRIGHT", journal, "BOTTOMRIGHT", -14, 36)

    local hint = Theme.Text(journal, 10, Theme.colors.muted,
        "Saved as you type. Drag the notes on your screen to move them, or their corner to resize.")
    hint:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMRIGHT", 16, 2)

    local testButton = Theme.Button(journal.bar, "Test mode", 90, function() options.onTest(journal.raid) end)
    testButton:SetPoint("RIGHT", journal.close, "LEFT", -8, 0)
    local exportButton = Theme.Button(journal.bar, "Export", 70, options.onExport)
    exportButton:SetPoint("RIGHT", testButton, "LEFT", -8, 0)
    local importButton = Theme.Button(journal.bar, "Import", 70, options.onImport)
    importButton:SetPoint("RIGHT", exportButton, "LEFT", -8, 0)

    local profileMenu = ns.NewProfileMenu(journal, options.profiles, function() journal:Select(journal.boss) end)
    local profileButton = Theme.Button(journal.bar, "", 170, function() profileMenu:SetShown(not profileMenu:IsShown()) end)
    profileButton:SetPoint("RIGHT", importButton, "LEFT", -8, 0)
    profileButton.label:SetWidth(154)
    profileButton.label:SetWordWrap(false)
    profileMenu:SetPoint("TOPRIGHT", profileButton, "BOTTOMRIGHT", 0, -4)

    local rows = {}

    local function GetRow(index)
        if not rows[index] then
            local row
            row = Theme.Row(list, ROW_HEIGHT, function() row.onSelect() end)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
            row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
            rows[index] = row
        end

        rows[index]:Show()
        return rows[index]
    end

    function journal:RenderList()
        local count = 0

        for _, raid in ipairs(options.raidSet.raids) do
            count = count + 1
            local row = GetRow(count)
            local open = raid == self.raid
            row.label:SetText(raid.name)
            row.label:SetTextColor(unpack(open and Theme.colors.accent or Theme.colors.text))
            row.note:SetText(tostring(#raid.bosses))
            row:SetSelected(false)
            row.onSelect = function() self:Select(notes:GetOrder(raid)[1]) end

            for index, raidBoss in ipairs(open and notes:GetOrder(raid) or {}) do
                count = count + 1
                row = GetRow(count)
                row.label:SetText(("   %d.  %s"):format(index, raidBoss.name))
                row.label:SetTextColor(unpack(raidBoss == self.boss and Theme.colors.text or Theme.colors.muted))
                row.note:SetText(notes:HasAny(raidBoss) and "notes" or options.plans:Has(raidBoss) and "plan" or "")
                row:SetSelected(raidBoss == self.boss)
                row.onSelect = function() self:Select(raidBoss) end

                if raidBoss == self.boss then
                    position:SetText(("Order %d of %d"):format(index, #raid.bosses))
                    earlier:SetUsable(index > 1)
                    later:SetUsable(index < #raid.bosses)
                end
            end
        end

        for index = count + 1, #rows do rows[index]:Hide() end
        list:SetHeight(count * ROW_HEIGHT)
    end

    function journal:Select(selected)
        self.boss = selected
        self.raid = selected.raid

        local saved = notes:Get(selected)
        raidName:SetText(self.raid.name:upper())
        bossName:SetText(selected.name)
        trash.area:SetText(saved.trash)
        boss.area:SetText(saved.boss)
        planEditor:Render(selected)
        profileButton.label:SetText("Profile: " .. options.profiles:ActiveName())

        self:RenderList()
        options.onChange()
    end

    function journal:Move(delta)
        notes:Move(self.boss, delta)
        self:RenderList()
        options.onChange()
    end

    journal.fields = { trash = trash.area, boss = boss.area }
    journal.rows = rows
    journal.planEditor, journal.profileMenu = planEditor, profileMenu
    journal.profileButton, journal.importButton, journal.exportButton = profileButton, importButton, exportButton
    journal:Select(notes:GetOrder(options.raidSet.raids[1])[1])
    journal:SetScript("OnShow", options.onChange)
    journal:SetScript("OnHide", options.onChange)

    return journal
end
