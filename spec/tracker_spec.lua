local wow = require("spec.helpers.wow")

describe("following a raid", function()
    for _, client in ipairs(wow.clients) do
        it("walks every raid from first boss to last on " .. client.name, function()
            local game = wow.load(client)

            for _, raid in ipairs(game.raidSet.raids) do
                game:zone(raid.id)

                for _, boss in ipairs(raid.bosses) do
                    assert.equal(boss.name, game:showing())
                    local eventID = boss.encounterIDs[#boss.encounterIDs]
                    game:pull(eventID)
                    game:kill(eventID)
                end

                assert.equal("Raid complete!", game:showing())
                game:leave()
                assert.is_nil(game:showing())
            end
        end)
    end

    it("stays on the boss after a wipe", function()
        local game = wow.load("Forever")
        game:zone(3052)
        game:pull(3484)
        game:wipe(3484)

        assert.equal("Amethrax", game:showing())
    end)

    it("follows the pull when bosses are done out of order", function()
        local game = wow.load("Forever")
        game:zone(2981)
        game:pull(3347)
        assert.equal("Council of Thorns", game:showing())

        game:kill(3347)
        assert.equal("Nythus the Dreambound", game:showing())
    end)

    it("goes back to skipped bosses at the end", function()
        local game = wow.load("Forever")
        game:zone(3052)
        game:kill(3488)

        assert.equal("Chillhowl", game:showing())
    end)

    it("uses the player's own order", function()
        local game = wow.load("Era")
        game.addon.notes:Move(game:boss(664), -1)
        game:zone(409)
        assert.equal("Magmadar", game:showing())

        game:kill(664)
        assert.equal("Lucifron", game:showing())
    end)

    it("picks up a saved raid after the last boss killed", function()
        local game = wow.load("Forever")
        game:lock(3052, 3491)
        game:lock(3052, 3484)
        game:zone(3052)

        assert.equal("Elder Tangleclaw", game:showing())
    end)

    it("corrects itself when lockouts arrive after zoning in", function()
        local game = wow.load("Era")
        game:zone(409)
        assert.equal("Lucifron", game:showing())
        assert.equal(1, game.raidInfoRequests)

        game:lock(409, 663)
        game:fire("UPDATE_INSTANCE_INFO")
        assert.equal("Magmadar", game:showing())
    end)

    it("does not let a lockout update override a boss picked by hand", function()
        local game = wow.load("Era")
        game:zone(409)
        game.addon.tracker:Step(1)
        game.addon.tracker:Step(1)
        game:fire("UPDATE_INSTANCE_INFO")

        assert.equal("Gehennas", game:showing())
    end)

    it("ignores lockouts for another difficulty", function()
        local game = wow.load("Wrath")
        game:lock(631, 1101, 3)
        game:zone(631, 4, 25)

        assert.equal("Lord Marrowgar", game:showing())
    end)

    it("starts fresh in the other raid size", function()
        local game = wow.load("Wrath")
        game:zone(631, 3, 10)
        game:kill(845)
        assert.equal("Lady Deathwhisper", game:showing())

        game:leave()
        game:zone(631, 4, 25)
        assert.equal("Lord Marrowgar", game:showing())
    end)

    it("remembers where it was after a run back from the graveyard", function()
        local game = wow.load("Forever")
        game:zone(3052)
        game:pull(3486)
        game:wipe(3486)
        game:leave()
        game:zone(3052)

        assert.equal("Elder Tangleclaw", game:showing())
    end)

    it("ignores encounters outside a tracked raid", function()
        local game = wow.load("Era")
        game:pull(663)
        game:kill(663)

        assert.is_nil(game:showing())
    end)

    describe("targeting", function()
        it("shows a boss by NPC ID, whatever the client's language", function()
            local game = wow.load("TBC Anniversary")
            game:zone(532)
            game:targetNpc(17521)

            assert.equal("Opera Event", game:showing())
        end)

        it("ignores trash, corpses, players and bosses already killed", function()
            local game = wow.load("Era")
            game:zone(409)
            game:kill(663)

            game:targetNpc(11658)
            game:targetNpc(11988, true)
            game:targetNpc(12118)
            game.target = { player = true }
            game:fire("PLAYER_TARGET_CHANGED")
            game.target = nil
            game:fire("PLAYER_TARGET_CHANGED")

            assert.equal("Magmadar", game:showing())
        end)

        it("does not switch bosses during a fight", function()
            local game = wow.load("Era")
            game:zone(409)
            game:pull(663)
            game:targetNpc(11988)

            assert.equal("Lucifron", game:showing())
        end)

        it("leaves secret units alone on Forever", function()
            local game = wow.load("Forever")
            game:zone(3052)
            game:targetNpc(259907)

            assert.equal("Chillhowl", game:showing())
        end)
    end)

    describe("the arrows", function()
        it("step through every boss and stop at both ends", function()
            local game = wow.load("Era")
            game:zone(249)
            game.addon.tracker:Step(-1)
            game.addon.tracker:Step(1)
            assert.equal("Onyxia", game:showing())
        end)

        it("go back to the last boss from a finished raid", function()
            local game = wow.load("Era")
            game:zone(249)
            game:kill(1084)
            game.addon.tracker:Step(-1)

            assert.equal("Onyxia", game:showing())
        end)
    end)
end)
