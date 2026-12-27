local wow = require("spec.helpers.wow")

describe("the journal", function()
    it("saves notes as they are typed and shows them on the overlay", function()
        local game = wow.load("Forever")
        game:slash("")
        game.addon.journal.fields.boss.edit:Type("spread out")
        game.addon.journal.fields.trash.edit:Type("cc the left pack")

        assert.same({ trash = "cc the left pack", boss = "spread out" }, game.savedVariables.char.profiles.Default.encounters[3491])
        assert.same({ trash = "cc the left pack", boss = "spread out" }, game.addon:GetView().notes)
    end)

    it("does not save over a boss when switching to another", function()
        local game = wow.load("Era", { char = { encounters = { [663] = { trash = "", boss = "decurse" } } } })
        game:slash("edit")
        game.addon.journal:Select(game:boss(664))
        game.addon.journal:Select(game:boss(663))

        assert.equal("decurse", game.savedVariables.char.profiles.Default.encounters[663].boss)
        assert.is_nil(game.savedVariables.char.profiles.Default.encounters[664])
    end)

    it("previews the selected boss, then returns to the raid when closed", function()
        local game = wow.load("Era")
        game:zone(409)
        game:slash("")
        game.addon.journal:Select(game:boss(617))
        assert.equal("Nefarian", game:showing())

        game:slash("")
        assert.equal("Lucifron", game:showing())
    end)

    it("opens a raid from the list", function()
        local game = wow.load("Era")
        local rows = game.addon.journal.rows
        rows[#game.raidSet.raids[1].bosses + 2]:Click()

        assert.equal("Onyxia's Lair", game.addon.journal.raid.name)
    end)
end)

describe("commands", function()
    it("hide and show the notes", function()
        local game = wow.load("Era")
        game:zone(409)
        game:slash("hide")
        assert.is_nil(game:showing())

        game:slash("show")
        assert.equal("Lucifron", game:showing())
    end)

    it("toggle and remember the minimap button", function()
        local game = wow.load("Era")
        game:slash("toggleMinimap")

        assert.is_false(game.minimapButtonShown)
        assert.is_true(game.savedVariables.profile.minimapButton.hide)
    end)

    it("print recent events when debugging is turned on", function()
        local game = wow.load("Era")
        game:zone(409)
        game:kill(663)
        game:slash("debug")

        assert.truthy(table.concat(game.output, "\n"):find("Magmadar (killed Lucifron)", 1, true))
    end)
end)

describe("test mode", function()
    local function Click(game, ...)
        for _, name in ipairs({ ... }) do game.addon.testPanel.buttons[name]:Click() end
    end

    for _, client in ipairs(wow.clients) do
        it("runs a whole raid from the city on " .. client.name, function()
            local game = wow.load(client)
            local raid = game.raidSet.raids[1]
            game:slash("test")
            assert.is_nil(game:showing())
            Click(game, "zoneIn")

            for _, boss in ipairs(raid.bosses) do
                assert.equal(boss.name, game:showing())
                Click(game, "pull", "wipe", "pull", "kill")
            end

            assert.equal("Raid complete!", game:showing())
            Click(game, "zoneOut")
            assert.is_nil(game:showing())
        end)
    end

    it("simulates targeting a boss", function()
        local game = wow.load("Era")
        game:slash("test")
        Click(game, "zoneIn")
        game.addon.testPanel.rows[4]:Click()
        Click(game, "target")

        assert.equal("Garr", game:showing())
    end)

    it("turns targeting off where the client hides targets", function()
        local game = wow.load("Forever")
        game:slash("test")
        Click(game, "zoneIn")

        assert.is_false(game.addon.testPanel.buttons.target:IsEnabled())
    end)

    it("logs the events it sends and what they did", function()
        local game = wow.load("Era")
        game:slash("test")
        Click(game, "zoneIn", "pull", "kill")

        local log = table.concat(game.addon.testPanel.test.log, "\n")
        assert.truthy(log:find("ENCOUNTER_END 663, Lucifron, 0, 40, 1", 1, true))
        assert.truthy(log:find("> Magmadar (killed Lucifron)", 1, true))
    end)

    it("leaves the real raid's progress alone", function()
        local game = wow.load("Era")
        game:zone(409)
        game:slash("test")
        Click(game, "zoneIn", "pull", "kill")
        assert.equal("Magmadar", game:showing())

        game.addon.testPanel:Hide()
        assert.equal("Lucifron", game:showing())
    end)

    it("ends when a real boss is pulled", function()
        local game = wow.load("Era")
        game:zone(409)
        game:slash("test")
        game:pull(666)

        assert.is_false(game.addon.testPanel:IsShown())
        assert.equal("Garr", game:showing())
    end)

    it("shows the test instead of the journal's preview", function()
        local game = wow.load("Era")
        game:slash("")
        game:slash("test")
        Click(game, "zoneIn", "pull", "kill")

        assert.equal("Magmadar", game:showing())
    end)
end)

describe("the location log", function()
    for _, client in ipairs(wow.clients) do
        it("saves where you move and pull in a raid on " .. client.name, function()
            local game = wow.load(client)
            local raid = game.raidSet.raids[1]
            local boss = raid.bosses[1]
            game:zone(raid.id)
            game:walk("Frozen Hall", 77)
            game:pull(boss.id)
            game:kill(boss.id)

            local log = game.savedVariables.global.locations
            local place = ('instance=%d map=77 subzone="Frozen Hall"'):format(raid.id)
            assert.equal(4, #log)
            assert.truthy(log[1]:find("PLAYER_ENTERING_WORLD instance=" .. raid.id .. " map=nil", 1, true))
            assert.truthy(log[2]:find("ZONE_CHANGED_INDOORS " .. place, 1, true))
            assert.truthy(log[3]:find("ENCOUNTER_START " .. place .. " encounter=" .. boss.id, 1, true))
            assert.truthy(log[4]:find("ENCOUNTER_END " .. place .. " encounter=" .. boss.id .. " success=1", 1, true))
        end)
    end

    it("stays empty outside raids and in test mode", function()
        local game = wow.load("Forever")
        game:walk("Valley of Strength", 85)
        game:slash("test")
        for _, name in ipairs({ "zoneIn", "pull", "kill" }) do game.addon.testPanel.buttons[name]:Click() end

        assert.same({}, game.savedVariables.global.locations)
    end)

    it("drops the oldest lines once it is full", function()
        local game = wow.load("Forever")
        game:zone(249)
        for step = 1, 2001 do game:walk("Area " .. step, 1) end

        local log = game.savedVariables.global.locations
        assert.equal(2000, #log)
        assert.truthy(log[1]:find('"Area 2"', 1, true))
    end)
end)
