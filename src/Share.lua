local _, ns = ...

-- Turns a profile into text and back, one setting per line. RaidNotes research
-- tools write this format too, so keep reading old versions of it.
local Share = {}
ns.Share = Share

local HEADER = "RaidNotes 1"
local ESCAPES = { ["\\"] = "\\\\", ["\n"] = "\\n", ["|"] = "\\p" }
local UNESCAPES = { ["\\"] = "\\", n = "\n", p = "|" }

local function Escape(text)
    return (text:gsub("[\\\n|]", ESCAPES))
end

local function Unescape(text)
    return (text:gsub("\\(.)", UNESCAPES))
end

local function WriteCooldown(cooldown)
    local key = ns.CooldownKey(cooldown)
    return cooldown.cooldown and key .. " " .. cooldown.cooldown or key
end

local function ReadCooldown(text)
    local kind, id, seconds = text:match("^(%a+):(%d+)%s*(%d*)$")
    if kind ~= "spell" and kind ~= "item" then return end
    if kind == "spell" and seconds == "" then return end
    return { [kind] = tonumber(id), cooldown = tonumber(seconds) }
end

local function SortedPairs(values)
    local keys = {}
    for key in pairs(values or {}) do table.insert(keys, key) end
    table.sort(keys)

    local index = 0
    return function()
        index = index + 1
        return keys[index], keys[index] and values[keys[index]]
    end
end

function Share.Export(name, profile, raidSet, lengths)
    local lines = { HEADER, "profile " .. Escape(name) }
    local function Write(field, value) table.insert(lines, field .. " " .. value) end

    for _, cooldown in ipairs(profile.cooldowns) do Write("cooldown", WriteCooldown(cooldown)) end
    for key, group in SortedPairs(profile.groups) do Write("group", key .. " " .. group) end

    for _, raid in ipairs(raidSet.raids) do
        for _, boss in ipairs(raid.bosses) do
            local notes, plan, length = profile.encounters[boss.id], profile.plans[boss.id], lengths[boss.id]

            if notes or plan or length then
                Write("boss", boss.id .. " " .. boss.name)
                if length then Write("length", length) end

                if plan then
                    for slot, trinket in SortedPairs(plan.trinkets) do Write("trinket", slot .. " " .. WriteCooldown(trinket)) end
                    if plan.healthPotion then Write("potion", "health") end
                    if plan.bane then Write("bane", Escape(plan.bane)) end
                    for group, uses in SortedPairs(plan.uses) do Write("uses", group .. " " .. Escape(uses)) end
                end

                if notes then
                    Write("trash", Escape(notes.trash))
                    Write("notes", Escape(notes.boss))
                end
            end
        end
    end

    return table.concat(lines, "\n")
end

local function PlanTable(entry, field)
    entry.plan = entry.plan or {}
    entry.plan[field] = entry.plan[field] or {}
    return entry.plan[field]
end

-- Each reader returns false when the value makes no sense
local BOSS_READERS = {
    length = function(entry, value)
        entry.length = tonumber(value:match("^%d+$"))
        return entry.length ~= nil
    end,
    trinket = function(entry, value)
        local slot, text = value:match("^([12]) (.+)$")
        local trinket = text and ReadCooldown(text)
        if not trinket or not trinket.item then return false end
        PlanTable(entry, "trinkets")[tonumber(slot)] = trinket
    end,
    potion = function(entry, value)
        if value ~= "health" and value ~= "damage" then return false end
        entry.plan = entry.plan or {}
        entry.plan.healthPotion = value == "health" or nil
    end,
    bane = function(entry, value)
        local bane = Unescape(value)
        if bane ~= "skip" and not ns.ParseBanes(bane) then return false end
        entry.plan = entry.plan or {}
        entry.plan.bane = bane
    end,
    uses = function(entry, value)
        local group, text = value:match("^(%S+) (.+)$")
        if not group then return false end
        PlanTable(entry, "uses")[group] = Unescape(text)
    end,
    trash = function(entry, value) entry.trash = Unescape(value) end,
    notes = function(entry, value) entry.boss = Unescape(value) end,
}

-- Returns what the text holds, or nil and why it can't be read
function Share.Parse(text, raidSet)
    local result = { bosses = {}, count = 0 }
    local entry
    local number = 0

    for line in (text:gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
        number = number + 1
        line = line:match("^%s*(.-)%s*$")
        local field, value = line:match("^(%S+)%s*(.*)$")
        local ok = true

        if number == 1 then
            if line ~= HEADER then return nil, "This isn't a RaidNotes profile." end
        elseif field == "profile" then
            result.name = Unescape(value)
            ok = value ~= ""
        elseif field == "cooldown" then
            local cooldown = ReadCooldown(value)
            ok = cooldown ~= nil and cooldown.cooldown ~= nil
            result.cooldowns = result.cooldowns or {}
            table.insert(result.cooldowns, cooldown)
        elseif field == "group" then
            local key, group = value:match("^(%S+) (%S+)$")
            ok = key ~= nil
            result.groups = result.groups or {}
            if ok then result.groups[key] = group end
        elseif field == "boss" then
            local boss = raidSet:GetBossByEncounter(tonumber(value:match("^%d+")))
            if not boss then return nil, ("Line %d: this client has no boss %s."):format(number, value) end
            entry = {}
            result.bosses[boss.id] = entry
            result.count = result.count + 1
        elseif field then
            local reader = BOSS_READERS[field]
            ok = reader and entry and reader(entry, value) ~= false
        end

        if not ok then return nil, ("Line %d can't be read: %s"):format(number, line) end
    end

    if not result.name then return nil, "The profile has no name." end
    return result
end

-- Replaces only what the text mentions, so an import can update a few bosses
function Share.Import(result, profiles, lengths)
    local profile = profiles:Get(result.name) or profiles:Create(result.name)
    profile.cooldowns = result.cooldowns or profile.cooldowns
    profile.groups = result.groups or profile.groups

    for bossID, entry in pairs(result.bosses) do
        profile.plans[bossID] = entry.plan or profile.plans[bossID]
        lengths[bossID] = entry.length or lengths[bossID]

        local notes = profile.encounters[bossID] or { trash = "", boss = "" }
        notes.trash = entry.trash or notes.trash
        notes.boss = entry.boss or notes.boss
        profile.encounters[bossID] = (notes.trash ~= "" or notes.boss ~= "") and notes or nil
    end

    profiles:Switch(result.name)
end
