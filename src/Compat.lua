local _, ns = ...

local Compat = {}
ns.Compat = Compat

local RAID_SETS = { "vanilla", "tbc", "wrath", "cata", "mists" }
local FOREVER_INTERFACE = 16000

local function IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end

-- Which raids exist is a fact about the game's content, not its API, so this
-- is the one place that looks at the interface version.
function Compat.GetRaidSet()
    local interface = select(4, GetBuildInfo())
    if interface >= FOREVER_INTERFACE and interface < 20000 then return ns.RaidSets.forever end

    return ns.RaidSets[RAID_SETS[math.floor(interface / 10000)]]
end

-- Forever hides who an enemy is from addons
function Compat.CanReadTargets()
    return not (C_Secrets and C_Secrets.HasSecretRestrictions and C_Secrets.HasSecretRestrictions())
end

function Compat.GetTargetNpcID()
    if not UnitExists("target") then return end

    local dead = UnitIsDead("target")
    if IsSecret(dead) or dead then return end

    local guid = UnitGUID("target")
    if IsSecret(guid) or not guid then return end

    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    if unitType == "Creature" or unitType == "Vehicle" then return tonumber(npcID) end
end

function Compat.GetInstance()
    local _, _, difficultyID, _, maxPlayers, _, _, instanceID = GetInstanceInfo()
    return { id = instanceID, difficultyID = difficultyID, maxPlayers = maxPlayers }
end

function Compat.GetLocation()
    return GetSubZoneText(), C_Map.GetBestMapForUnit("player")
end

function Compat.IsBossKilled(instance, boss)
    if not (C_RaidLocks and C_RaidLocks.IsEncounterComplete) then return false end

    for _, encounterID in ipairs(boss.encounterIDs) do
        if C_RaidLocks.IsEncounterComplete(instance.id, encounterID, instance.difficultyID) then return true end
    end

    return false
end

function Compat.RequestLockouts()
    RequestRaidInfo()
end
