local wow = require("spec.helpers.wow")

local ORC_WARLOCK = { class = "WARLOCK", race = "Orc" }
local BLOOD_FURY, AMPLIFY_CURSE = 20572, 18288
local TRINKET = 272438

local function AddAmplifyCurse(game)
    game.spellCooldowns[AMPLIFY_CURSE] = 180
    game:holdSpell(AMPLIFY_CURSE)
    game.addon.groupWindow.addButton:Click()
end

describe("a boss plan", function()
    local game, editor, window, boss

    local function Load(client, player)
        game = wow.load(client or "Forever", nil, player or ORC_WARLOCK)
        game.itemNames[TRINKET] = "Weakness Analyzer"
        game.itemTooltips[TRINKET] = { "Weakness Analyzer", "Use: Raises your chance to crit by 5%. (6 |4Min:Min; Cooldown)" }
        game:slash("")
        editor = game.addon.journal.planEditor
        window = game.addon.groupWindow
        editor.editGroups:Click()
        boss = game.addon.journal.boss
        if player == nil then AddAmplifyCurse(game) end
    end

    local function Groups()
        local groups = {}
        for _, group in ipairs(game.addon.plans:GetGroups(boss)) do
            local keys = {}
            for index, cooldown in ipairs(group.cooldowns) do keys[index] = game.ns.CooldownKey(cooldown) end
            table.insert(groups, group.label .. ": " .. table.concat(keys, " ") .. " = " .. group.uses)
        end
        return groups
    end

    local function Label(row)
        return ((row.when or "") .. " " .. row.text):match("^%s*(.-)%s*$")
    end

    local function Rows()
        local rows = {}
        for index, row in ipairs(game.addon:GetView().plan) do
            local keys = {}
            for slot, cooldown in ipairs(row.cooldowns) do keys[slot] = game.ns.CooldownKey(cooldown) end
            rows[index] = Label(row) .. ": " .. table.concat(keys, " ")
        end
        return rows
    end

    local function DragIcon(row, icon, target)
        icon = window.rows[row].icons[icon]
        target.mouseOver = true
        icon.scripts.OnDragStop(icon)
        target.mouseOver = false
    end

    it("groups cooldowns by length and uses them on pull", function()
        Load()

        assert.same({ "2m: spell:20572 potion = pull", "3m: spell:18288 = pull" }, Groups())
    end)

    it("stays off the notes of classes without cooldowns until something is planned", function()
        Load("Era", { class = "WARRIOR", race = "Orc" })
        assert.is_nil(game.addon:GetView().plan)

        editor.potions.health:Click()
        assert.same({ "Save for health: potion" }, Rows())
    end)

    for _, client in ipairs(wow.clients) do
        it("groups an on-use trinket by the cooldown in its tooltip on " .. client.name, function()
            Load(client.name)
            game:holdItem(TRINKET)
            editor.slots[1].scripts.OnReceiveDrag()

            assert.is_nil(game.cursor)
            assert.equal("6m: item:272438 = pull", Groups()[3])
        end)
    end

    it("keeps a passive trinket out of the cooldowns", function()
        Load()
        game:holdItem(1)
        editor.slots[2]:Click()

        assert.equal("Equip: item:1", Rows()[1])
        assert.equal(2, #Groups())

        editor.slots[2]:Click("RightButton")
        assert.is_false(game.addon.plans:Has(boss))
    end)

    it("takes the potion out of the 2 minute group when it is saved for health", function()
        Load()
        assert.is_true(editor.potions.damage.selected)
        editor.potions.health:Click()

        assert.equal("2m: spell:20572 = pull", Groups()[1])
        assert.is_true(editor.potions.health.selected)
        assert.is_false(editor.potions.damage.selected)
    end)

    it("saves when to use each group as it is typed", function()
        Load()
        editor.rows[1].inputs.time:Type("2:0")
        editor.rows[1].inputs.time:Type("2:08")
        editor.rows[1].inputs.health:Type("40, 20%")
        editor.rows[1].inputs.text:Type("after web spray, if alive")
        editor.rows[2].modes.skip:Click()

        assert.same({
            "2m: spell:20572 potion = pull, 2:08, 40%, 20%, after web spray, if alive",
            "3m: spell:18288 = skip",
        }, Groups())
    end)

    local function Selected(row)
        local selected = {}
        for mode, button in pairs(editor.rows[row].modes) do
            if button.selected then table.insert(selected, mode) end
        end
        table.sort(selected)
        return table.concat(selected, " ")
    end

    it("switches when to use a group without losing what was typed", function()
        Load()
        local row = editor.rows[1]
        assert.equal("pull", Selected(1))

        row.modes.text:Click()
        assert.equal("pull", Selected(1))

        row.inputs.text:Type("after web spray")
        row.modes.pull:Click()
        assert.equal("text", Selected(1))

        row.modes.pull:Click()
        row.modes.text:Click()
        assert.equal("pull", Selected(1))
        assert.equal("after web spray", row.inputs.text:GetText())

        row.modes.text:Click()
        row.modes.skip:Click()
        assert.equal("skip", Selected(1))
        assert.equal("after web spray", row.inputs.text:GetText())

        row.modes.text:Click()
        assert.equal("text", Selected(1))
        assert.equal("2m: spell:20572 potion = after web spray", Groups()[1])
    end)

    for _, client in ipairs(wow.clients) do
        it("lists your own trinkets under a slot on " .. client.name, function()
            Load(client.name)
            game.worn[13] = TRINKET
            game.bag = { 500, 501, 502, TRINKET }
            game.otherItems[500] = true
            game.itemTooltips[501] = { "Rune", "Equip: Increases damage done to Undead by magical spells and effects by up to 48." }
            game.itemTooltips[502] = { "Fang", "Equip: +60 Attack Power when fighting Beasts and Undead." }
            boss.mobType = "Beast"
            editor.slots[1].scripts.OnEnter(editor.slots[1])

            local listed = {}
            for index, row in ipairs(editor.picker.rows) do listed[index] = row.trinket.item .. " " .. row.note:GetText() end
            assert.same({ "502 vs Beast, Undead", TRINKET .. " use", "501 vs Undead" }, listed)

            editor.picker.rows[1]:Click()
            assert.is_false(editor.picker:IsShown())
            assert.same({ item = 502 }, game.addon.plans:GetTrinket(boss, 1))
        end)
    end

    it("shows one row for each moment of the fight", function()
        Load()
        editor.banes.modes.skip:Click()
        editor.length:Type("2:05")
        game:holdItem(TRINKET)
        editor.slots[1]:Click()
        editor.rows[1].inputs.text:Type("0:55 (62%)")
        editor.rows[2].modes.skip:Click()
        editor.rows[3].inputs.time:Type("1:40")

        assert.same({
            "Equip: item:272438",
            "0:00 On pull: spell:20572 potion item:272438",
            "0:55 (62%): spell:20572 potion",
            "1:40: item:272438",
            "Don't use: spell:18288",
        }, Rows())

        local shown = game.addon.overlay.planRows
        assert.equal("On pull", shown[2].text:GetText())
        assert.equal(3, #shown[2].cooldowns)
        assert.equal(TRINKET, shown[1].icons[1].texture)
        assert.is_true(game.addon.overlay.equipDivider:IsShown())

        editor.slots[1]:Click("RightButton")
        assert.is_false(shown[5].icons[1]:IsShown())
        assert.is_false(shown[1].icons[3]:IsShown())
        assert.is_false(game.addon.overlay.equipDivider:IsShown())
    end)

    it("puts boss percentages in order using the fight length", function()
        Load()
        editor.banes.modes.skip:Click()
        editor.length:Type("5:00")
        editor.rows[1].inputs.health:Type("70, 20")
        editor.rows[2].inputs.time:Type("2:00")
        editor.rows[2].inputs.text:Type("after web spray")

        local moments = {}
        for index, row in ipairs(game.addon:GetView().plan) do moments[index] = Label(row) end
        assert.same({ "0:00 On pull", "70%", "2:00", "20%", "After web spray" }, moments)
    end)

    it("puts custom text in order by the time it mentions", function()
        Load()
        editor.banes.modes.skip:Click()
        editor.length:Type("2:30")
        editor.rows[1].inputs.time:Type("2:00")
        editor.rows[2].inputs.text:Type("first Doom expiring (1:00)")

        local moments = {}
        for index, row in ipairs(game.addon:GetView().plan) do moments[index] = Label(row) end
        assert.same({ "0:00 On pull", "1:00 First Doom expiring", "2:00" }, moments)
    end)

    it("puts the events of the fight on a timeline", function()
        Load()
        editor.banes.modes.skip:Click()
        local overlay = game.addon.overlay
        editor.length:Type("2:15")
        editor.potions.health:Click()
        game:holdItem(TRINKET)
        editor.slots[1]:Click()
        editor.rows[1].modes.cooldown:Click()
        editor.rows[3].inputs.text:Type("first Doom expiring (1:00)")

        local shown = {}
        for index, row in ipairs(overlay.planRows) do
            if row.text:IsShown() then
                shown[index] = { row.when:GetText(), row.text:GetText(), row.dot:IsShown() }
            end
        end
        assert.same({
            { "", "Equip", false },
            { "0:00", "On pull", true },
            { "1:00", "First Doom expiring", true },
            { "2:00", "On cooldown", true },
            { "", "Save for health", false },
        }, shown)
        assert.is_true(overlay.rail:IsShown())

        for _, row in ipairs(editor.rows) do row.modes.skip:Click() end
        assert.is_false(overlay.rail:IsShown())
    end)

    it("keeps a time in the middle of custom text", function()
        Load()
        editor.rows[1].inputs.text:Type("after the 1:00 adds die")
        assert.equal("1:00 After the 1:00 adds die: spell:20572 potion", Rows()[2])
    end)

    it("works out when a cooldown is ready again", function()
        local function Moments()
            local moments = {}
            for index, row in ipairs(game.addon:GetView().plan) do moments[index] = Label(row) end
            return moments
        end

        Load()
        editor.banes.modes.skip:Click()
        editor.length:Type("2:15")
        editor.rows[1].modes.cooldown:Click()
        editor.rows[2].inputs.text:Type("first Doom expiring (1:00)")
        assert.same({ "0:00 On pull", "1:00 First Doom expiring", "2:00 On cooldown" }, Moments())

        editor.length:Type("5:00")
        editor.rows[1].inputs.time:Type("2:30")
        assert.same({ "0:00 On pull", "1:00 First Doom expiring", "2:30", "4:30 On cooldown" }, Moments())

        editor.length:Type("1:30")
        editor.rows[1].inputs.time:Type("")
        assert.same({ "0:00 On pull", "1:00 First Doom expiring" }, Moments())
    end)

    it("doesn't guess when a cooldown of unknown length is ready again", function()
        Load()
        editor.banes.modes.skip:Click()
        game.itemTooltips[TRINKET] = { "Weakness Analyzer", "Use:" }
        game:holdItem(TRINKET)
        editor.slots[1]:Click()
        editor.length:Type("2:15")
        editor.rows[1].modes.cooldown:Click()
        assert.equal("On cooldown: item:272438", Rows()[3])
    end)

    it("can use a group on pull, on cooldown, or both", function()
        Load()
        editor.rows[1].modes.cooldown:Click()
        assert.equal("2m: spell:20572 potion = pull, cd", Groups()[1])
        assert.equal("2:00 On cooldown: spell:20572 potion", Rows()[2])

        editor.rows[1].modes.pull:Click()
        assert.equal("On cooldown: spell:20572 potion", Rows()[2])
        assert.equal("cooldown", Selected(1))

        editor.rows[1].modes.skip:Click()
        editor.rows[1].modes.cooldown:Click()
        assert.equal("cooldown", Selected(1))
    end)

    it("reads a trinket's cooldown again if its tooltip wasn't loaded when it was picked", function()
        Load()
        local tooltip = game.itemTooltips[TRINKET]
        game.itemTooltips[TRINKET] = { "Weakness Analyzer", "Use:" }
        game:holdItem(TRINKET)
        editor.slots[1]:Click()
        assert.equal("Use: item:272438 = pull", Groups()[1])

        game.itemTooltips[TRINKET] = tooltip
        assert.equal("6m: item:272438 = pull", Groups()[3])
    end)

    it("opens with /rn too", function()
        Load()
        game.slashCommands.rn("")
        assert.is_false(game.addon.journal:IsShown())
    end)

    it("closes the trinket list when the mouse leaves it", function()
        Load()
        editor.slots[1].mouseOver = true
        editor.slots[1].scripts.OnEnter(editor.slots[1])
        editor.picker.scripts.OnUpdate(editor.picker)
        assert.is_true(editor.picker:IsShown())

        editor.slots[1].mouseOver = false
        editor.picker.scripts.OnUpdate(editor.picker)
        assert.is_false(editor.picker:IsShown())
    end)

    it("moves a trinket picked for the other slot instead of using it twice", function()
        Load()
        game.addon.plans:SetTrinket(boss, 1, { item = 1 })
        game.addon.plans:SetTrinket(boss, 2, { item = 2 })
        game.addon.plans:SetTrinket(boss, 1, { item = 2 })

        assert.equal(2, game.addon.plans:GetTrinket(boss, 1).item)
        assert.equal(1, game.addon.plans:GetTrinket(boss, 2).item)
    end)

    it("splits a group on every boss, keeping its timing, and combines it again", function()
        Load()
        editor.rows[1].inputs.health:Type("35")
        DragIcon(1, 2, window.newGroup)
        assert.same({ "2m: spell:20572 = pull, 35%", "2m: potion = pull, 35%", "3m: spell:18288 = pull" }, Groups())
        boss = boss.raid.bosses[2]
        assert.same({ "2m: spell:20572 = pull", "2m: potion = pull", "3m: spell:18288 = pull" }, Groups())

        DragIcon(2, 1, window.rows[1])
        assert.same({ "2m: spell:20572 potion = pull", "3m: spell:18288 = pull" }, Groups())
    end)

    it("does not hand an emptied group's timing to the next one", function()
        Load()
        DragIcon(1, 2, window.newGroup)
        editor.rows[2].inputs.health:Type("35")
        DragIcon(2, 1, window.rows[1])
        DragIcon(1, 1, window.newGroup)

        for _, group in ipairs(Groups()) do assert.truthy(group:find("= pull$")) end
    end)

    it("combines groups of different lengths and splits them again", function()
        Load()
        DragIcon(2, 1, window.rows[1])
        assert.same({ "2m+3m: spell:20572 potion spell:18288 = pull" }, Groups())

        DragIcon(1, 3, window.newGroup)
        assert.same({ "2m: spell:20572 potion = pull", "3m: spell:18288 = pull" }, Groups())
        assert.is_nil(game.addon.profiles:Active().groups)
    end)

    it("leaves a group of one alone when it is dropped on New group", function()
        Load()
        DragIcon(2, 1, window.newGroup)
        assert.is_nil(game.addon.profiles:Active().groups)
    end)

    it("lists your own on-use trinkets, but only uses the ones picked for a boss", function()
        Load()
        game.worn[13] = TRINKET
        game.bag = { 501 }
        game.addon:Refresh()
        assert.equal("6m", window.rows[3].label:GetText())
        assert.is_nil(window.rows[4])
        assert.equal(2, #Groups())

        game:holdItem(TRINKET)
        window.addButton:Click()
        assert.equal(2, #Groups())
    end)

    it("adds a dragged consumable to every boss and removes it with a right click", function()
        Load()
        game.otherItems[99] = true
        game.itemTooltips[99] = { "Rune", "Use: Restores mana. (5 Min Cooldown)" }
        game:holdItem(99)
        window.addButton:Click()
        boss = boss.raid.bosses[2]
        assert.equal("5m: item:99 = pull", Groups()[3])

        window.rows[3].icons[1]:Click("RightButton")
        assert.equal(2, #Groups())
    end)

    local function BaneRows()
        local rows = {}
        for _, row in ipairs(game.addon:GetView().plan or {}) do
            for _, cooldown in ipairs(row.cooldowns) do
                if cooldown.spell == 603 or cooldown.spell == 11713 then table.insert(rows, Label(row)) end
            end
        end
        return rows
    end

    local AGONY_ONLY = { "0:00 On pull  \194\183  Agony" }
    local ONE_DOOM = { "0:00 On pull  \194\183  Doom", "1:00 Agony after Doom lands" }

    for length, expected in pairs({
        ["0:45"] = AGONY_ONLY,
        ["1:06"] = AGONY_ONLY,
        ["1:07"] = ONE_DOOM,
        ["1:30"] = ONE_DOOM,
        ["2:06"] = ONE_DOOM,
        ["2:07"] = { "0:00 On pull  \194\183  Doom x2", "2:00 Agony after Doom lands" },
        ["3:20"] = { "0:00 On pull  \194\183  Doom x3", "3:00 Agony after Doom lands" },
    }) do
        it("plans the banes of a fight of " .. length, function()
            Load()
            editor.length:Type(length)
            assert.same(expected, BaneRows())
        end)
    end

    it("asks for a fight length before planning banes", function()
        Load()
        assert.same({}, BaneRows())
        assert.equal("Set a fight length to plan banes.", editor.banes.note:GetText())

        editor.length:Type("1:30")
        assert.are_not.equal("Set a fight length to plan banes.", editor.banes.note:GetText())
    end)

    it("shares the pull row with the cooldowns used then", function()
        Load()
        editor.length:Type("1:30")
        assert.equal("0:00 On pull  \194\183  Doom: spell:603 spell:20572 potion spell:18288", Rows()[1])
    end)

    it("keeps one bane for the whole fight, or none, on bosses that need it", function()
        Load()
        editor.length:Type("3:20")
        editor.banes.modes.agony:Click()
        assert.same(AGONY_ONLY, BaneRows())
        assert.is_true(editor.banes.modes.agony.selected)

        editor.banes.modes.doom:Click()
        assert.same({ "0:00 On pull  \194\183  Doom" }, BaneRows())

        editor.banes.modes.skip:Click()
        assert.same({}, BaneRows())

        editor.banes.modes.auto:Click()
        assert.equal(2, #BaneRows())
        assert.is_false(game.addon.plans:Has(boss))
    end)

    it("follows custom bane steps and keeps them when switched off", function()
        Load()
        editor.banes.modes.custom:Click()
        assert.is_true(editor.banes.modes.auto.selected)

        local steps = { "0:00 On pull  \194\183  Agony", "0:30 Doom", "1:30 Agony after Doom lands" }
        editor.banes.input:Type("agony, 0:30 doom, 1:30 agony")
        assert.same(steps, BaneRows())
        assert.is_true(editor.banes.modes.custom.selected)

        editor.banes.input:Type("agony, 0:30 doom, 1:30 ag")
        assert.same(steps, BaneRows())
        editor.banes.input:Type("agony, 0:30 doom, 1:30 agony")

        editor.banes.modes.auto:Click()
        assert.same({}, BaneRows())
        assert.equal("agony, 0:30 doom, 1:30 agony", editor.banes.input:GetText())

        editor.banes.modes.custom:Click()
        assert.same(steps, BaneRows())
    end)

    it("plans banes only for warlocks on clients that have them", function()
        for _, client in ipairs(wow.clients) do
            Load(client.name)
            editor.length:Type("1:30")
            assert.equal(client.name == "Forever", editor.banes:IsShown())
            assert.equal(client.name == "Forever" and 2 or 0, #BaneRows())
        end

        Load("Forever", { class = "MAGE", race = "Troll" })
        editor.length:Type("1:30")
        assert.is_false(editor.banes:IsShown())
        assert.is_nil(game.addon:GetView().plan)
    end)

    it("shows the mob type and fight length on the notes", function()
        Load()
        editor.length:Type("1:3")
        assert.equal("Beast", game.addon:GetView().detail)

        editor.length:Type("1:30")
        assert.equal("Beast  \194\183  ~1:30", game.addon:GetView().detail)
    end)
end)

describe("profiles", function()
    local function Load()
        local game = wow.load("Forever", nil, ORC_WARLOCK)
        game:slash("")
        return game, game.addon.journal
    end

    it("keep separate notes and plans, but share the fight length", function()
        local game, journal = Load()
        journal.fields.boss.edit:Type("demo notes")
        journal.planEditor.length:Type("1:30")

        journal.profileMenu:Show()
        journal.profileMenu.name:Type("Affliction")
        journal.profileMenu.buttons.copy:Click()
        journal.fields.boss.edit:Type("affliction notes")
        journal.planEditor.rows[1].inputs.health:Type("20")
        assert.equal("Profile: Affliction", journal.profileButton.label:GetText())

        journal.profileMenu:Show()
        journal.profileMenu.rows[2]:Click()
        assert.equal("demo notes", journal.fields.boss.edit:GetText())
        assert.equal("", journal.planEditor.rows[1].inputs.health:GetText())
        assert.equal(90, game.addon.plans:GetLength(journal.boss))
    end)

    it("ask before deleting, and never delete the last one", function()
        local game, journal = Load()
        local menu = journal.profileMenu
        menu:Show()
        assert.is_false(menu.buttons.delete:IsEnabled())
        assert.is_false(menu.buttons.copy:IsEnabled())

        menu.name:Type("Demonology")
        menu.buttons.copy:Click()
        menu:Show()
        menu.buttons.delete:Click()
        assert.equal("Demonology", game.addon.profiles:ActiveName())
        menu.buttons.delete:Click()
        assert.same({ "Default" }, game.addon.profiles:Names())
    end)

    it("can be renamed", function()
        local game, journal = Load()
        journal.fields.boss.edit:Type("spread")
        journal.profileMenu:Show()
        journal.profileMenu.name:Type("Demonology")
        journal.profileMenu.buttons.rename:Click()

        assert.same({ "Demonology" }, game.addon.profiles:Names())
        assert.equal("spread", journal.fields.boss.edit:GetText())
    end)
end)

describe("sharing", function()
    local function Export(game)
        local window = game.addon.exportWindow
        window:Hide()
        game.addon.journal.exportButton:Click()
        return window.area.edit:GetText()
    end

    it("copies a profile to another character", function()
        local game = wow.load("Forever", nil, ORC_WARLOCK)
        game.itemTooltips[TRINKET] = { "Use: Crit. (6 Min Cooldown)" }
        game:slash("")
        AddAmplifyCurse(game)
        local journal = game.addon.journal
        local editor = journal.planEditor
        journal.fields.trash.edit:Type("sheep")
        journal.fields.boss.edit:Type("line one\nback\\slash |cffff0000red|r")
        editor.length:Type("2:05")
        editor.potions.health:Click()
        game.addon.plans:Set(journal.boss, "agony, 0:30 doom", "bane")
        game:holdItem(TRINKET)
        editor.slots[1]:Click()
        editor.rows[1].inputs.health:Type("20")
        local window = game.addon.groupWindow
        editor.editGroups:Click()
        window.rows[1].mouseOver = true
        window.rows[2].icons[1].scripts.OnDragStop(window.rows[2].icons[1])
        assert.same({ ["spell:18288"] = "120" }, game.addon.profiles:Active().groups)
        local text = Export(game)

        local other = wow.load("Forever")
        other.addon.journal.profileMenu:Show()
        other.addon.journal.profileMenu.name:Type("Mine")
        other.addon.journal.profileMenu.buttons.rename:Click()
        other.addon.importWindow:Show()
        other.addon.importWindow.area.edit:Type(text)
        other.addon.importWindow.import:Click()

        assert.equal("Default", other.addon.profiles:ActiveName())
        assert.same({ "Default", "Mine" }, other.addon.profiles:Names())
        assert.same(game.savedVariables.char.profiles.Default, other.savedVariables.char.profiles.Default)
        assert.same(game.savedVariables.char.lengths, other.savedVariables.char.lengths)
        assert.equal(text, Export(other))
    end)

    it("leaves alone what the imported text does not mention", function()
        local game = wow.load("Forever", nil, ORC_WARLOCK)
        game:slash("")
        AddAmplifyCurse(game)
        local journal = game.addon.journal
        journal.fields.boss.edit:Type("my notes")
        game.addon.importWindow:Show()
        game.addon.importWindow.area.edit:Type("RaidNotes 1\nprofile Default\nboss 3491 Chillhowl\nlength 90\nuses 120 pull, 20%")
        game.addon.importWindow.import:Click()

        assert.equal("my notes", journal.fields.boss.edit:GetText())
        assert.equal("20", journal.planEditor.rows[1].inputs.health:GetText())
        assert.equal(2, #game.addon.profiles:Active().cooldowns)
        assert.same({ spell = BLOOD_FURY, cooldown = 120 }, game.addon.profiles:Active().cooldowns[1])
        assert.same({ spell = AMPLIFY_CURSE, cooldown = 180 }, game.addon.profiles:Active().cooldowns[2])
    end)

    it("explains text it cannot read", function()
        local game = wow.load("Forever")
        local window = game.addon.importWindow
        window:Show()

        for text, problem in pairs({
            ["hello"] = "This isn't a RaidNotes profile.",
            ["RaidNotes 1\nboss 3491"] = "The profile has no name.",
            ["RaidNotes 1\nprofile A\nboss 663 Lucifron"] = "Line 3: this client has no boss 663 Lucifron.",
            ["RaidNotes 1\nprofile A\nboss"] = "Line 3: this client has no boss .",
            ["RaidNotes 1\nprofile A\nlength 90"] = "Line 3 can't be read: length 90",
            ["RaidNotes 1\nprofile A\nboss 3491\ntrinket 3 item:1"] = "Line 4 can't be read: trinket 3 item:1",
            ["RaidNotes 1\nprofile A\nboss 3491\nbane elements"] = "Line 4 can't be read: bane elements",
            ["RaidNotes 1\nprofile A\ngroup item:1"] = "Line 3 can't be read: group item:1",
            ["RaidNotes 1\nprofile A\ncooldown item:1"] = "Line 3 can't be read: cooldown item:1",
        }) do
            window.area.edit:Type(text)
            assert.equal(problem, window.status:GetText())
            assert.is_false(window.import:IsEnabled())
        end
    end)
end)
