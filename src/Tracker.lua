local _, ns = ...

-- Decides which boss's notes to show. It only sees the game through `world`,
-- so test mode can run the same code against a pretend raid.
local Tracker = {}
Tracker.__index = Tracker

function ns.NewTracker(options)
    return setmetatable({
        raidSet = options.raidSet,
        notes = options.notes,
        world = options.world,
        log = options.log,
        inside = false,
        killed = {},
    }, Tracker)
end

function Tracker:IsKilled(boss)
    return self.killed[boss] or self.world.IsBossKilled(self.instance, boss)
end

function Tracker:Show(boss, reason)
    if boss ~= self.boss then self.log((boss and boss.name or "Raid complete") .. " (" .. reason .. ")") end
    self.boss = boss
end

-- The next living boss after the last kill, or the first one that was skipped
function Tracker:ShowNext(reason)
    local bosses = self.notes:GetOrder(self.raid)
    local last = 0

    for index, boss in ipairs(bosses) do
        if self.lastKill == boss or (not self.lastKill and self:IsKilled(boss)) then last = index end
    end

    for offset = 1, #bosses do
        local boss = bosses[(last + offset - 1) % #bosses + 1]
        if not self:IsKilled(boss) then return self:Show(boss, reason) end
    end

    self:Show(nil, reason)
end

function Tracker:UpdateZone()
    local instance = self.world.GetInstance()
    local raid = self.raidSet:GetRaid(instance.id)

    if not raid then
        if self.inside then self.log("Left " .. self.raid.name) end
        self.inside = false
        self.fighting = nil
        return
    end

    -- 10 and 25 player raids have separate lockouts
    local key = instance.id .. ":" .. tostring(instance.maxPlayers)
    local entered = not self.inside or key ~= self.key
    self.instance = instance
    self.inside = true
    if not entered then return end

    self.log("Entered " .. raid.name)

    if key ~= self.key then
        self.key = key
        self.raid = raid
        self.killed = {}
        self.lastKill = nil
        self.boss = nil
        self.automatic = true
    end

    if not self.boss or self:IsKilled(self.boss) then
        self.automatic = true
        self:ShowNext("zoned in")
    end

    self.world.RequestLockouts()
end

function Tracker:UpdateLockouts()
    if self.inside and self.automatic and not self.fighting then self:ShowNext("lockout") end
end

function Tracker:StartEncounter(encounterID)
    local boss = self.raidSet:GetBossByEncounter(encounterID)
    if not (self.inside and boss and boss.raid == self.raid) then return end

    self.fighting = boss
    self.automatic = false
    self:Show(boss, "pulled")
end

function Tracker:EndEncounter(encounterID, success)
    local boss = self.raidSet:GetBossByEncounter(encounterID)
    if not (self.inside and boss and boss.raid == self.raid) then return end

    self.fighting = nil
    if success ~= 1 then return end

    self.killed[boss] = true
    self.lastKill = boss
    self.automatic = true
    self:ShowNext("killed " .. boss.name)
end

function Tracker:UpdateTarget()
    if not self.inside or self.fighting then return end

    local npcID = self.world.GetTargetNpcID()
    if not npcID then return end

    for _, boss in ipairs(self.raid.bosses) do
        if boss.npcs[npcID] and not self:IsKilled(boss) then
            self.automatic = false
            return self:Show(boss, "targeted")
        end
    end
end

-- Previous and next buttons
function Tracker:Step(delta)
    if not self.inside then return end

    local bosses = self.notes:GetOrder(self.raid)
    local current = #bosses + 1
    for index, boss in ipairs(bosses) do
        if boss == self.boss then current = index end
    end

    local boss = bosses[current + delta]
    if not boss then return end

    self.automatic = false
    self:Show(boss, "picked by hand")
end

local HANDLERS = {
    PLAYER_ENTERING_WORLD = Tracker.UpdateZone,
    ZONE_CHANGED_NEW_AREA = Tracker.UpdateZone,
    PLAYER_DIFFICULTY_CHANGED = Tracker.UpdateZone,
    UPDATE_INSTANCE_INFO = Tracker.UpdateLockouts,
    PLAYER_TARGET_CHANGED = Tracker.UpdateTarget,
    ENCOUNTER_START = Tracker.StartEncounter,
    ENCOUNTER_END = function(self, encounterID, _, _, _, success) self:EndEncounter(encounterID, success) end,
}
ns.TrackerEvents = HANDLERS

function Tracker:OnEvent(event, ...)
    HANDLERS[event](self, ...)
end
