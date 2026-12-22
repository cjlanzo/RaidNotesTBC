local _, ns = ...

-- Runs the real tracker against a pretend raid by sending it the same events
-- the game would.
local TestMode = {}
TestMode.__index = TestMode

local OUTSIDE = { id = 0 }
local GROUP_SIZE = 40

function ns.NewTestMode(raidSet, notes, raid)
    local test = setmetatable({ raid = raid, log = {}, killed = {}, instance = OUTSIDE }, TestMode)

    test.tracker = ns.NewTracker({
        raidSet = raidSet,
        notes = notes,
        log = function(message) table.insert(test.log, "  > " .. message) end,
        world = {
            GetInstance = function() return test.instance end,
            IsBossKilled = function(_, boss) return test.killed[boss] or false end,
            GetTargetNpcID = function() return test.target end,
            RequestLockouts = function() end,
        },
    })

    return test
end

function TestMode:Fire(event, ...)
    local arguments = { ... }
    for index, argument in ipairs(arguments) do arguments[index] = tostring(argument) end

    table.insert(self.log, event .. (#arguments > 0 and " " .. table.concat(arguments, ", ") or ""))
    self.tracker:OnEvent(event, ...)
end

function TestMode:ZoneIn()
    self.instance = { id = self.raid.id, difficultyID = 0, maxPlayers = GROUP_SIZE }
    self:Fire("PLAYER_ENTERING_WORLD")
end

function TestMode:ZoneOut()
    self.instance = OUTSIDE
    self.fighting = nil
    self:Fire("PLAYER_ENTERING_WORLD")
end

function TestMode:Target(boss)
    self.target = next(boss.npcs)
    self:Fire("PLAYER_TARGET_CHANGED")
end

function TestMode:Pull(boss)
    self.fighting = boss
    self:Fire("ENCOUNTER_START", boss.id, boss.name, 0, GROUP_SIZE)
end

function TestMode:EndPull(success)
    local boss = self.fighting
    self.fighting = nil
    if success then self.killed[boss] = true end
    self:Fire("ENCOUNTER_END", boss.id, boss.name, 0, GROUP_SIZE, success and 1 or 0)
end

function TestMode:Wipe() self:EndPull(false) end
function TestMode:Kill() self:EndPull(true) end
