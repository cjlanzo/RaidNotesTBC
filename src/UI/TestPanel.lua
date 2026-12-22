local _, ns = ...

local Theme = ns.Theme
local ROW_HEIGHT = 22
local WIDTH = 340
local LOG_LINES = 200

-- options: raidSet, notes, canTarget, onStart(raid), onStop(), onChange()
function ns.NewTestPanel(options)
    local panel = Theme.Window("RaidNotesTestMode", "Test Mode", WIDTH, 600)
    panel:SetPoint("RIGHT", -60, 0)

    local previousRaid = Theme.ArrowButton(panel, "left", function() panel:SwitchRaid(-1) end)
    previousRaid:SetPoint("TOPLEFT", 12, -44)
    local nextRaid = Theme.ArrowButton(panel, "right", function() panel:SwitchRaid(1) end)
    nextRaid:SetPoint("TOPRIGHT", -12, -44)
    local raidName = Theme.Text(panel, 13, Theme.colors.accent)
    raidName:SetPoint("LEFT", previousRaid, "RIGHT", 6, 0)
    raidName:SetPoint("RIGHT", nextRaid, "LEFT", -6, 0)
    raidName:SetJustifyH("CENTER")

    local listPanel = Theme.Panel(panel)
    listPanel:SetPoint("TOPLEFT", 12, -72)
    listPanel:SetPoint("TOPRIGHT", -12, -72)
    listPanel:SetHeight(238)

    local list = CreateFrame("Frame", nil, listPanel)
    list:SetSize(WIDTH - 38, 1)
    local listScroll = Theme.Scroll(listPanel, list)
    listScroll:SetPoint("TOPLEFT", 4, -4)
    listScroll:SetPoint("BOTTOMRIGHT", -10, 4)

    local buttons = {}

    local function AddButton(name, text, column, line, action)
        local button = Theme.Button(panel, text, 100, function()
            action(panel.test)
            panel:FollowTracker()
            options.onChange()
        end)
        button:SetPoint("TOPLEFT", listPanel, "BOTTOMLEFT", (column - 1) * 108, -10 - (line - 1) * 30)
        buttons[name] = button
    end

    AddButton("zoneIn", "Zone in", 1, 1, function(test) test:ZoneIn() end)
    AddButton("target", "Target boss", 2, 1, function(test) test:Target(panel.boss) end)
    AddButton("zoneOut", "Zone out", 3, 1, function(test) test:ZoneOut() end)
    AddButton("pull", "Pull boss", 1, 2, function(test) test:Pull(panel.boss) end)
    AddButton("wipe", "Wipe", 2, 2, function(test) test:Wipe() end)
    AddButton("kill", "Kill", 3, 2, function(test) test:Kill() end)

    local logPanel = Theme.Panel(panel, Theme.colors.field)
    logPanel:SetPoint("TOPLEFT", listPanel, "BOTTOMLEFT", 0, -74)
    logPanel:SetPoint("BOTTOMRIGHT", -12, 44)

    local logContent = CreateFrame("Frame", nil, logPanel)
    logContent:SetSize(WIDTH - 50, 1)
    local logScroll = Theme.Scroll(logPanel, logContent)
    logScroll:SetPoint("TOPLEFT", 8, -8)
    logScroll:SetPoint("BOTTOMRIGHT", -12, 8)
    local logText = Theme.Text(logContent, 10, Theme.colors.muted)
    logText:SetPoint("TOPLEFT")
    logText:SetPoint("TOPRIGHT")
    logText:SetSpacing(2)

    local reset = Theme.Button(panel, "Start over", 100, function() panel:Start(panel.raid) end)
    reset:SetPoint("BOTTOMLEFT", 12, 12)
    local hint = Theme.Text(panel, 10, Theme.colors.muted)
    hint:SetPoint("LEFT", reset, "RIGHT", 10, 0)
    hint:SetWidth(WIDTH - 134)
    hint:SetText(options.canTarget and "Real raids are not affected."
        or "This client hides targets from addons, so targeting a boss does nothing.")

    local rows = {}

    local function GetRow(index)
        if not rows[index] then
            local row
            row = Theme.Row(list, ROW_HEIGHT, function()
                panel.boss = row.boss
                panel:Render()
            end)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
            row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
            rows[index] = row
        end

        rows[index]:Show()
        return rows[index]
    end

    function panel:Render()
        local test = self.test
        local inside, fighting = test.tracker.inside, test.fighting
        local order = options.notes:GetOrder(self.raid)

        raidName:SetText(self.raid.name)

        for index, boss in ipairs(order) do
            local row = GetRow(index)
            local shown = inside and test.tracker.boss == boss
            row.boss = boss
            row.label:SetText(("%d.  %s"):format(index, boss.name))
            row:SetSelected(boss == self.boss)

            local note, color = "", Theme.colors.muted
            if fighting == boss then
                note, color = "fighting", Theme.colors.danger
            elseif test.killed[boss] then
                note = "killed"
            elseif shown then
                note, color = "showing", Theme.colors.accent
            end
            row.note:SetText(note)
            row.note:SetTextColor(unpack(color))
            row.label:SetTextColor(unpack(test.killed[boss] and Theme.colors.muted or Theme.colors.text))
        end

        for index = #order + 1, #rows do rows[index]:Hide() end
        list:SetHeight(#order * ROW_HEIGHT)

        local alive = not test.killed[self.boss]
        buttons.zoneIn:SetUsable(not inside)
        buttons.zoneOut:SetUsable(inside)
        buttons.target:SetUsable(options.canTarget and inside and alive)
        buttons.pull:SetUsable(inside and not fighting and alive)
        buttons.wipe:SetUsable(fighting ~= nil)
        buttons.kill:SetUsable(fighting ~= nil)

        logText:SetText(table.concat(test.log, "\n", math.max(1, #test.log - LOG_LINES + 1)))
        logContent:SetHeight(logText:GetStringHeight())
        logScroll:UpdateScrollChildRect()
        logScroll:ScrollTo(logScroll:GetVerticalScrollRange())
    end

    -- Select what the tracker shows, so Pull and Kill walk through the raid
    function panel:FollowTracker()
        self.boss = self.test.tracker.boss or self.boss
        self:Render()
    end

    function panel:Start(raid)
        self.raid = raid
        self.boss = options.notes:GetOrder(raid)[1]
        self.test = options.onStart(raid)
        self:Render()
        self:Show()
    end

    function panel:SwitchRaid(delta)
        local raids = options.raidSet.raids
        for index, raid in ipairs(raids) do
            if raid == self.raid then return self:Start(raids[(index + delta - 1) % #raids + 1]) end
        end
    end

    panel.buttons = buttons
    panel.rows = rows
    panel:SetScript("OnHide", options.onStop)

    return panel
end
