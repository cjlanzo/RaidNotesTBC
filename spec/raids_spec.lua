local wow = require("spec.helpers.wow")

describe("raid data", function()
    for _, client in ipairs(wow.clients) do
        describe("on " .. client.name, function()
            local game

            before_each(function() game = wow.load(client) end)

            it("lists that client's raids", function()
                assert.equal(game.ns.RaidSets[client.raidSet], game.raidSet)
            end)

            it("never uses an encounter, raid or NPC ID twice", function()
                local raids, encounters = {}, {}

                for _, raid in ipairs(game.raidSet.raids) do
                    assert.is_nil(raids[raid.id], raid.name)
                    raids[raid.id] = true

                    local npcs = {}
                    for _, boss in ipairs(raid.bosses) do
                        assert.is_not_nil(next(boss.npcs), boss.name)

                        for _, encounterID in ipairs(boss.encounterIDs) do
                            assert.is_nil(encounters[encounterID], boss.name)
                            encounters[encounterID] = true
                        end

                        for npcID in pairs(boss.npcs) do
                            assert.is_nil(npcs[npcID], boss.name)
                            npcs[npcID] = true
                        end
                    end
                end
            end)
        end)
    end

    it("has the Forever raids", function()
        local sizes = {}
        for _, raid in ipairs(wow.load("Forever").raidSet.raids) do sizes[raid.name] = #raid.bosses end

        assert.same({ ["The Barrow Deeps"] = 9, ["Hyjal Summit"] = 13, ["Onyxia's Lair"] = 1 }, sizes)
    end)
end)
