local wow = require("spec.helpers.wow")

describe("saved notes", function()
    local function Names(game, raidID)
        local names = {}
        for index, boss in ipairs(game.addon.notes:GetOrder(game.raidSet:GetRaid(raidID))) do names[index] = boss.name end
        return names
    end

    it("reads notes saved by version 4", function()
        local game = wow.load("Era", { char = { encounters = { [663] = { trash = "sheep", boss = "decurse" } } } })

        assert.same({ trash = "sheep", boss = "decurse" }, game.addon.notes:Get(game:boss(663)))
    end)

    it("reads Wrath notes on clients that renumbered the encounters", function()
        local game = wow.load("Wrath", { char = { encounters = { [845] = { trash = "", boss = "bone storm" } } } })

        assert.equal("bone storm", game.addon.notes:Get(game:boss(1101)).boss)
    end)

    it("fills in the order numbers version 4 left out", function()
        local game = wow.load("Era", { char = { raidOrder = { [409] = { [663] = 2, [664] = 1 } } } })
        local names = Names(game, 409)

        assert.same({ "Magmadar", "Lucifron", "Gehennas" }, { names[1], names[2], names[3] })
    end)

    it("renumbers every boss when one moves, so duplicates go away", function()
        local game = wow.load("Era", { char = { raidOrder = { [409] = { [663] = 3, [664] = 3, [665] = 3 } } } })

        game.addon.notes:Move(game:boss(665), -1)

        local seen = {}
        for _, number in pairs(game.savedVariables.char.raidOrder[409]) do
            assert.is_nil(seen[number])
            seen[number] = true
        end
        assert.equal(10, #seen)
        assert.equal("Gehennas", Names(game, 409)[2])
    end)

    it("does not move the first boss earlier", function()
        local game = wow.load("Era")
        game.addon.notes:Move(game:boss(663), -1)

        assert.equal("Lucifron", Names(game, 409)[1])
    end)

    it("forgets a boss once both notes are empty", function()
        local game = wow.load("Era")
        local lucifron = game:boss(663)

        game.addon.notes:Set(lucifron, "boss", "decurse")
        assert.is_true(game.addon.notes:HasAny(lucifron))

        game.addon.notes:Set(lucifron, "boss", "")
        assert.is_false(game.addon.notes:HasAny(lucifron))
    end)
end)
