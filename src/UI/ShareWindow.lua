local _, ns = ...

local Theme = ns.Theme

local function NewTextWindow(name, title, help)
    local window = Theme.Window(name, title, 560, 420)
    window:SetPoint("CENTER")

    window.help = Theme.Text(window, 12, Theme.colors.muted, help)
    window.help:SetPoint("TOPLEFT", 14, -48)

    function window:AddArea(onTyped)
        self.area = Theme.TextArea(self, onTyped)
        self.area:SetPoint("TOPLEFT", 14, -72)
        self.area:SetPoint("BOTTOMRIGHT", -14, 46)
    end

    return window
end

-- options: profiles, raidSet, lengths
function ns.NewExportWindow(options)
    local window = NewTextWindow("RaidNotesExport", "Export profile", "Press Ctrl+C to copy this text, then send it to someone.")

    local function Fill()
        local name = options.profiles:ActiveName()
        window.title:SetText(("Export profile \"%s\""):format(name))
        window.area:SetText(ns.Share.Export(name, options.profiles:Active(), options.raidSet, options.lengths))
        window.area.edit:SetFocus()
        window.area.edit:HighlightText()
    end

    window:AddArea(Fill)
    window:SetScript("OnShow", Fill)
    return window
end

-- options: profiles, raidSet, lengths, onImport()
function ns.NewImportWindow(options)
    local window = NewTextWindow("RaidNotesImport", "Import a profile", "Paste a RaidNotes profile here with Ctrl+V.")
    local parsed

    local status = Theme.Text(window, 12)
    status:SetPoint("BOTTOMLEFT", 14, 18)
    status:SetPoint("BOTTOMRIGHT", -120, 18)

    local import = Theme.Button(window, "Import", 90, function()
        ns.Share.Import(parsed, options.profiles, options.lengths)
        window:Hide()
        options.onImport()
    end)
    import:SetPoint("BOTTOMRIGHT", -14, 12)

    window:AddArea(function(text)
        local problem
        parsed, problem = ns.Share.Parse(text, options.raidSet)
        import:SetUsable(parsed ~= nil)

        if parsed then
            local action = options.profiles:Get(parsed.name) and "Updates your profile" or "Creates the profile"
            status:SetText(("%s \"%s\" (%d bosses)."):format(action, parsed.name, parsed.count))
        else
            status:SetText(problem)
        end
        status:SetTextColor(unpack(parsed and Theme.colors.accent or Theme.colors.danger))
    end)

    window:SetScript("OnShow", function()
        window.area:SetText("")
        window.area.edit:SetFocus()
        status:SetText("")
        import:SetUsable(false)
    end)

    window.import, window.status = import, status
    return window
end
