local ADDON_NAME, ns = ...

local Theme = ns.Theme
local PREFIX = "|cff40d1b5RaidNotes:|r "
local LOG_LINES = 100
local LOCATION_LINES = 2000
local ICON = "Interface\\Icons\\INV_Misc_Head_Murloc_01"

local RaidNotes = LibStub("AceAddon-3.0"):NewAddon(ADDON_NAME, "AceConsole-3.0")

local LOCATION_EVENTS = {
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
    "ENCOUNTER_START", "ENCOUNTER_END",
}

local DEFAULTS = {
    profile = {
        minimapButton = { hide = false },
    },
    global = {
        locations = {},
    },
    char = {
        raidOrder = {},
        lengths = {},
        framePos = { point = "CENTER", xOfs = -640, yOfs = 0, width = 400, height = 400 },
    },
}

local HELP = {
    "/raidnotes or /rn - open or close the journal",
    "/raidnotes test - simulate a raid",
    "/raidnotes show, /raidnotes hide - show or hide the notes",
    "/raidnotes minimap - show or hide the minimap button",
    "/raidnotes debug - print recent events, and new ones as they happen",
}

local function Print(message)
    print(PREFIX .. message)
end

function RaidNotes:OnInitialize()
    self.db = LibStub("AceDB-3.0"):New(ADDON_NAME, DEFAULTS)
    self.raidSet = ns.Compat.GetRaidSet()
    self.profiles = ns.NewProfiles(self.db.char, ns.StartingCooldowns(select(2, UnitClass("player")), (select(2, UnitRace("player")))))
    self.notes = ns.NewNotes(self.db.char, self.profiles)
    self.plans = ns.NewPlans(self.profiles, self.db.char.lengths, ns.Compat.HasBanes())
    self.log = {}

    self.tracker = ns.NewTracker({
        raidSet = self.raidSet,
        notes = self.notes,
        log = function(message) self:Log(message) end,
        world = {
            GetInstance = ns.Compat.GetInstance,
            IsBossKilled = ns.Compat.IsBossKilled,
            GetTargetNpcID = ns.Compat.GetTargetNpcID,
            RequestLockouts = ns.Compat.RequestLockouts,
        },
    })

    local function Refresh() self:Refresh() end

    self.overlay = ns.NewOverlay(self.db.char.framePos, function(delta)
        self:ActiveTracker():Step(delta)
        if self.test then self.testPanel:FollowTracker() end
        self:Refresh()
    end)

    self.testPanel = ns.NewTestPanel({
        raidSet = self.raidSet,
        notes = self.notes,
        canTarget = ns.Compat.CanReadTargets(),
        onStart = function(raid) return self:StartTest(raid) end,
        onStop = function() self:StopTest() end,
        onChange = Refresh,
    })

    local shareOptions = {
        profiles = self.profiles,
        raidSet = self.raidSet,
        lengths = self.db.char.lengths,
        onImport = function() self.journal:Select(self.journal.boss) end,
    }
    self.importWindow = ns.NewImportWindow(shareOptions)
    self.exportWindow = ns.NewExportWindow(shareOptions)

    self.groupWindow = ns.NewGroupWindow(self.plans, function() self.journal:Select(self.journal.boss) end)

    self.journal = ns.NewJournal({
        raidSet = self.raidSet,
        notes = self.notes,
        plans = self.plans,
        profiles = self.profiles,
        onImport = function() self.importWindow:Show() end,
        onExport = function() self.exportWindow:Show() end,
        onEditGroups = function() self.groupWindow:Show() end,
        onChange = Refresh,
        onTest = function(raid) self.testPanel:Start(raid) end,
    })

    self:RegisterChatCommand("raidnotes", "OnCommand")
    self:RegisterChatCommand("rn", "OnCommand")
    self:AddMinimapButton()
    self:ListenForEvents()
end

function RaidNotes:ListenForEvents()
    local listener = CreateFrame("Frame")
    for event in pairs(ns.TrackerEvents) do listener:RegisterEvent(event) end
    listener:SetScript("OnEvent", function(_, event, ...) self:OnEvent(event, ...) end)

    local locationListener = CreateFrame("Frame")
    for _, event in ipairs(LOCATION_EVENTS) do locationListener:RegisterEvent(event) end
    locationListener:SetScript("OnEvent", function(_, event, ...) self:LogLocation(event, ...) end)
end

-- Saved to disk, to learn which areas of a raid belong to which boss
function RaidNotes:LogLocation(event, ...)
    if not self.tracker.inside then return end

    local instance = ns.Compat.GetInstance()
    local subzone, mapID = ns.Compat.GetLocation()
    local detail = ""
    if event == "ENCOUNTER_START" then
        detail = (" encounter=%s"):format(tostring((...)))
    elseif event == "ENCOUNTER_END" then
        detail = (" encounter=%s success=%s"):format(tostring((...)), tostring((select(5, ...))))
    end

    local message = ("%s instance=%s map=%s subzone=%q%s"):format(event, tostring(instance.id), tostring(mapID), subzone or "", detail)
    self:Log(message)

    local locations = self.db.global.locations
    table.insert(locations, date("%Y-%m-%d %H:%M:%S ") .. message)
    if #locations > LOCATION_LINES then table.remove(locations, 1) end
end

function RaidNotes:OnEvent(event, ...)
    if event == "ENCOUNTER_START" then
        self:Log(("%s %s"):format(event, tostring((...))))

        if self.test then
            self.testPanel:Hide()
            Print("Test mode ended because a boss was pulled.")
        end
    elseif event == "ENCOUNTER_END" then
        self:Log(("%s %s success=%s"):format(event, tostring((...)), tostring((select(5, ...)))))
    end

    self.tracker:OnEvent(event, ...)
    self:Refresh()
end

function RaidNotes:Log(message)
    table.insert(self.log, message)
    if #self.log > LOG_LINES then table.remove(self.log, 1) end
    if self.debugging then Print(message) end
end

function RaidNotes:ActiveTracker()
    return self.test and self.test.tracker or self.tracker
end

function RaidNotes:StartTest(raid)
    self.test = ns.NewTestMode(self.raidSet, self.notes, raid)
    self:Refresh()
    return self.test
end

function RaidNotes:StopTest()
    self.test = nil
    self:Refresh()
end

local function DescribeBoss(boss, seconds)
    local parts = {}
    if boss.mobType then table.insert(parts, boss.mobType) end
    if seconds then table.insert(parts, "~" .. ns.FormatTime(seconds)) end
    return table.concat(parts, "  \194\183  ")
end

function RaidNotes:GetView()
    if self.journal:IsShown() and not self.test then
        local boss = self.journal.boss
        return {
            raid = boss.raid,
            status = "PREVIEW",
            title = boss.name,
            detail = DescribeBoss(boss, self.plans:GetLength(boss)),
            notes = self.notes:Get(boss),
            plan = self.plans:Describe(boss),
            canStep = false,
        }
    end

    local tracker = self:ActiveTracker()
    if not tracker.inside or self.hidden and not self.test then return end

    local boss = tracker.boss
    local view = { raid = tracker.raid, status = self.test and "TEST" or nil, canStep = true }

    if boss then
        view.title = boss.name
        view.detail = DescribeBoss(boss, self.plans:GetLength(boss))
        view.notes = self.notes:Get(boss)
        view.plan = self.plans:Describe(boss)
        view.color = tracker.fighting == boss and Theme.colors.danger or nil
    else
        view.title = "Raid complete!"
        view.color = Theme.colors.accent
    end

    return view
end

function RaidNotes:Refresh()
    -- The windows report changes while they are still being built
    if not self.journal then return end

    self.overlay:Render(self:GetView())
    self.overlay:SetUnlocked(self.journal:IsShown())
    if self.groupWindow:IsShown() then self.groupWindow:Render() end
end

function RaidNotes:ToggleJournal()
    self.journal:SetShown(not self.journal:IsShown())
end

function RaidNotes:SetNotesHidden(hidden)
    self.hidden = hidden
    self:Refresh()
    Print(hidden and "Notes hidden until you type /raidnotes show or reload."
        or self.tracker.inside and "Notes shown."
        or "Notes will show when you enter a raid.")
end

function RaidNotes:ToggleDebug()
    self.debugging = not self.debugging
    if self.debugging then
        for _, message in ipairs(self.log) do Print(message) end
    end
    Print("Debug messages " .. (self.debugging and "on." or "off."))
end

function RaidNotes:ToggleMinimapButton()
    local button = self.db.profile.minimapButton
    button.hide = not button.hide

    local icon = LibStub("LibDBIcon-1.0")
    if button.hide then icon:Hide(ADDON_NAME) else icon:Show(ADDON_NAME) end
end

function RaidNotes:AddMinimapButton()
    local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(ADDON_NAME, {
        type = "launcher",
        text = ADDON_NAME,
        icon = ICON,
        OnClick = function() self:ToggleJournal() end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("Raid Notes")
            tooltip:AddLine("Click to open the journal", 1, 1, 1)
        end,
    })

    LibStub("LibDBIcon-1.0"):Register(ADDON_NAME, launcher, self.db.profile.minimapButton)
end

function RaidNotes:OnCommand(input)
    local command = input:match("^%s*(.-)%s*$"):lower()

    if command == "" or command == "edit" then
        self:ToggleJournal()
    elseif command == "test" then
        self.testPanel:Start(self.journal.raid)
    elseif command == "show" or command == "hide" then
        self:SetNotesHidden(command == "hide")
    elseif command == "minimap" or command == "toggleminimap" then
        self:ToggleMinimapButton()
    elseif command == "debug" then
        self:ToggleDebug()
    else
        for _, line in ipairs(HELP) do Print(line) end
    end
end
