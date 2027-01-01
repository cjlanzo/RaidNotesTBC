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

local POTIONS = {
    damage = { item = 250937, name = "Damage potion", icon = "Interface\\Icons\\INV_Potion_60" },
    health = { item = 13446, name = "Health potion", icon = "Interface\\Icons\\INV_Potion_54" },
}

-- Only Forever has the Major Spellblasting Potion, so other clients show a general icon and name
local function GetPotionItem(kind)
    local item = POTIONS[kind].item
    return C_Item.GetItemIconByID(item) and item
end

function Compat.GetIcon(cooldown)
    if cooldown.potion then
        local item = GetPotionItem(cooldown.potion)
        return item and C_Item.GetItemIconByID(item) or POTIONS[cooldown.potion].icon
    end
    if cooldown.spell then return C_Spell.GetSpellTexture(cooldown.spell) end
    return C_Item.GetItemIconByID(cooldown.item)
end

-- Item names arrive later if the client hasn't seen the item yet
function Compat.GetItemName(itemID)
    local name = C_Item.GetItemNameByID(itemID)
    if not name then C_Item.RequestLoadItemDataByID(itemID) end
    return name
end

local BANE_OF_HAVOC = 1225228

-- On other clients Doom and Agony are curses, or work differently
function Compat.HasBanes()
    return select(2, UnitClass("player")) == "WARLOCK" and C_Spell.DoesSpellExist(BANE_OF_HAVOC)
end

function Compat.ShowTooltip(owner, cooldown)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local item = cooldown.item or cooldown.potion and GetPotionItem(cooldown.potion)
    if cooldown.spell then
        GameTooltip:SetSpellByID(cooldown.spell)
    elseif item then
        GameTooltip:SetItemByID(item)
    else
        GameTooltip:SetText(POTIONS[cooldown.potion].name)
    end
    GameTooltip:Show()
end

local SCANNER = "RaidNotesScanner"

local function GetItemTooltip(itemID)
    local lines = {}

    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local tooltip = C_TooltipInfo.GetItemByID(itemID)
        for index, line in ipairs(tooltip and tooltip.lines or {}) do lines[index] = line.leftText or "" end
        return lines
    end

    local scanner = _G[SCANNER] or CreateFrame("GameTooltip", SCANNER, nil, "GameTooltipTemplate")
    scanner:SetOwner(UIParent, "ANCHOR_NONE")
    scanner:SetItemByID(itemID)
    for index = 1, scanner:NumLines() do lines[index] = _G[SCANNER .. "TextLeft" .. index]:GetText() or "" end
    return lines
end

-- Nil for passive items. Only the tooltip says how long an item's cooldown is,
-- so an item it can't read counts as 0. The text can hold unexpanded plurals,
-- such as "6 |4Min:Min;".
function Compat.GetItemCooldown(itemID)
    if not C_Item.GetItemSpell(itemID) then return end

    for _, line in ipairs(GetItemTooltip(itemID)) do
        local text = line:gsub("|4([^:;]*):[^;]*;", "%1"):match("%(([^()]*) Cooldown%)")
        if text then
            local hours, minutes, seconds = text:match("(%d+) H"), text:match("(%d+) Min"), text:match("(%d+) Sec")
            return (hours or 0) * 3600 + (minutes or 0) * 60 + (seconds or 0)
        end
    end

    return 0
end

function Compat.IsTrinket(itemID)
    return select(4, C_Item.GetItemInfoInstant(itemID)) == "INVTYPE_TRINKET"
end

local FIRST_TRINKET_SLOT, LAST_TRINKET_SLOT = 13, 14
local LAST_BAG = 4

-- Worn trinkets, then the ones in the player's bags, each with its tooltip text
function Compat.GetOwnedTrinkets()
    local trinkets, seen = {}, {}

    local function Add(itemID)
        if not itemID or seen[itemID] or not Compat.IsTrinket(itemID) then return end

        seen[itemID] = true
        table.insert(trinkets, {
            trinket = { item = itemID, cooldown = Compat.GetItemCooldown(itemID) },
            lines = GetItemTooltip(itemID),
        })
    end

    for slot = FIRST_TRINKET_SLOT, LAST_TRINKET_SLOT do Add(GetInventoryItemID("player", slot)) end
    for bag = 0, LAST_BAG do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do Add(C_Container.GetContainerItemID(bag, slot)) end
    end

    return trinkets
end

-- The spell or item being dragged with the mouse
function Compat.GetCursorCooldown()
    local kind, id, _, spellID = GetCursorInfo()
    if kind == "item" then return { item = id, cooldown = Compat.GetItemCooldown(id) } end
    if kind == "spell" then return { spell = spellID, cooldown = math.floor((GetSpellBaseCooldown(spellID) or 0) / 1000) } end
end
