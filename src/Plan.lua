local _, ns = ...

-- Which trinkets, potion, banes and cooldowns to use on each boss, and when.
--
-- A cooldown is { spell = id } or { item = id }, plus its length in seconds.
-- Items without a length are passive. Cooldowns are grouped by length unless
-- the profile moves one to another group.
local Plans = {}
Plans.__index = Plans

local DAMAGE_POTION = { potion = "damage", cooldown = 120 }
local HEALTH_POTION = { potion = "health", cooldown = 120 }
local DEFAULT_USES = "pull"
local CUSTOM_GROUP = "custom"

local RACE_COOLDOWNS = {
    Orc = { { spell = 20572, cooldown = 120 } },
    Troll = { { spell = 20554, cooldown = 180 } },
}

-- Other classes start empty, so their notes look the way they always did
function ns.StartingCooldowns(class, race)
    return class == "WARLOCK" and RACE_COOLDOWNS[race] or {}
end

function ns.CooldownKey(cooldown)
    if cooldown.potion then return "potion" end
    return cooldown.spell and "spell:" .. cooldown.spell or "item:" .. cooldown.item
end

function ns.FormatTime(seconds)
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

function ns.ParseTime(text)
    local minutes, seconds = text:match("^%s*(%d+):(%d%d)%s*$")
    if minutes then return minutes * 60 + seconds end
    return tonumber(text:match("^%s*(%d+)%s*s?%s*$"))
end

local function ParseUse(text)
    local plain = text:lower():gsub("^at%s+", "")

    if plain == "pull" or plain == "on pull" then return { kind = "pull" } end
    if plain == "cd" or plain == "on cd" or plain == "on cooldown" then return { kind = "cooldown" } end
    if plain == "skip" or plain == "don't use" then return { kind = "skip" } end

    local percent = plain:match("^(%d+%.?%d*)%s*%%$")
    if percent then return { kind = "health", percent = percent } end

    local seconds = (plain:find(":", 1, true) or plain:find("s$")) and ns.ParseTime(plain)
    if seconds then return { kind = "time", seconds = seconds } end

    return { kind = "text", text = text }
end

-- "pull, 20%, after web spray" -> a list of uses
function ns.ParseUses(text)
    local uses = {}

    for part in text:gmatch("[^,]+") do
        part = part:match("^%s*(.-)%s*$")
        if part ~= "" then
            local use, previous = ParseUse(part), uses[#uses]
            if use.kind == "text" and previous and previous.kind == "text" and not part:find("^%d+:%d%d") then
                previous.text = previous.text .. ", " .. part
            else
                table.insert(uses, use)
            end
        end
    end

    return uses
end

local RANKS = { pull = 1, cooldown = 2, timed = 3, text = 4, health = 5, skip = 6 }
local GUESSED_LENGTH = 180

-- What a use looks like on the notes, and where it goes in the fight
local function DescribeUse(use, length)
    if use.kind == "pull" then return { when = "0:00", text = "On pull", rank = RANKS.pull, seconds = 0 } end
    if use.kind == "cooldown" then return { text = "On cooldown", rank = RANKS.cooldown, seconds = 0 } end
    if use.kind == "skip" then return { text = "Don't use", rank = RANKS.skip, seconds = 0 } end
    if use.kind == "time" then
        return { when = ns.FormatTime(use.seconds), text = "", rank = RANKS.timed, seconds = use.seconds }
    end

    local text = use.kind == "health" and use.percent .. "%" or use.text
    local time, percent = text:match("%d+:%d%d"), text:match("(%d+%.?%d*)%%")
    local seconds = time and ns.ParseTime(time) or percent and (length or GUESSED_LENGTH) * (1 - percent / 100)
    local rank = seconds and RANKS.timed or RANKS.text
    if use.kind == "health" then return { when = text, text = "", rank = rank, seconds = seconds } end

    -- The time has its own column, so "first Doom expiring (1:00)" doesn't need to repeat it
    if time then text = text:gsub("%s*%(~?%d+:%d%d%)$", ""):gsub("^%d+:%d%d%s+", "") end
    return { when = time, text = (text:gsub("^%l", string.upper)), rank = rank, seconds = seconds or 0 }
end

-- When a cooldown used whenever it's ready comes back up, given the times it's already planned for
local function GetReadyTimes(planned, cooldown, length)
    table.sort(planned)

    local ready = {}
    for index, seconds in ipairs(planned) do
        local nextUse = planned[index + 1]
        local time = seconds + cooldown
        while nextUse and time + cooldown <= nextUse or not nextUse and length and time < length do
            table.insert(ready, time)
            time = time + cooldown
        end
        if not nextUse and not length then table.insert(ready, time) end
    end
    return ready
end

local TYPED_MODES = { "time", "health", "text" }

-- Splits "pull, 1:30, 20%" into { pull = true, time = "1:30", health = "20" }
local function ReadModes(text)
    local modes = {}
    local function Append(mode, value) modes[mode] = modes[mode] and modes[mode] .. ", " .. value or value end

    for _, use in ipairs(ns.ParseUses(text)) do
        if use.kind == "time" then
            Append("time", ns.FormatTime(use.seconds))
        elseif use.kind == "health" then
            Append("health", use.percent)
        elseif use.kind == "text" then
            Append("text", use.text)
        else
            modes[use.kind] = true
        end
    end

    return modes
end

local function WriteModes(modes)
    if modes.skip then return "skip" end

    local parts = {}
    if modes.pull then table.insert(parts, "pull") end
    if modes.cooldown then table.insert(parts, "cd") end
    for part in (modes.time or ""):gmatch("[^,]+") do
        local seconds = ns.ParseTime(part)
        if seconds then table.insert(parts, ns.FormatTime(seconds)) end
    end
    for percent in (modes.health or ""):gmatch("%d+%.?%d*") do table.insert(parts, percent .. "%") end
    if modes.text and modes.text ~= "" then table.insert(parts, modes.text) end

    return table.concat(parts, ", ")
end

local MOB_WORDS = {
    undead = "Undead", demon = "Demon", beast = "Beast", dragonkin = "Dragonkin",
    elemental = "Elemental", giant = "Giant", humanoid = "Humanoid", mechanical = "Mechanical",
}

-- The creature types a trinket's bonus is limited to, such as "damage done to Undead and Demons"
local function GetMobTypes(lines)
    local types = {}

    for _, line in ipairs(lines) do
        line = line:lower()
        for _, limit in ipairs({ "damage done to ", "against ", "fighting ", "attacking " }) do
            local _, last = line:find(limit, 1, true)
            for word, name in pairs(last and MOB_WORDS or {}) do
                if line:find(word, last, true) then types[name] = true end
            end
        end
    end

    local names = {}
    for name in pairs(types) do table.insert(names, name) end
    table.sort(names)
    return names
end

-- Puts trinkets made for this boss's creature type first, and ones made for another type last
function ns.RankTrinkets(owned, mobType)
    local choices = {}

    for index, entry in ipairs(owned) do
        local types = GetMobTypes(entry.lines)
        local fit = 0
        if mobType and #types > 0 then
            fit = -1
            for _, name in ipairs(types) do
                if mobType:find(name, 1, true) then fit = 1 end
            end
        end

        local note = #types > 0 and "vs " .. table.concat(types, ", ") or entry.trinket.cooldown and "use" or "passive"
        table.insert(choices, { trinket = entry.trinket, fit = fit, note = note, index = index })
    end

    table.sort(choices, function(a, b)
        if a.fit ~= b.fit then return a.fit > b.fit end
        return a.index < b.index
    end)
    return choices
end

function ns.NewPlans(profiles, lengths, hasBanes)
    return setmetatable({ profiles = profiles, lengths = lengths, hasBanes = hasBanes }, Plans)
end

function Plans:Get(boss)
    return self.profiles:Active().plans[boss.id] or {}
end

function Plans:Has(boss)
    return self.profiles:Active().plans[boss.id] ~= nil
end

-- Changes one value, given its path inside the plan. Tables left empty are dropped.
function Plans:Set(boss, value, field, key)
    local plans = self.profiles:Active().plans
    local plan = plans[boss.id] or {}

    if key then
        plan[field] = plan[field] or {}
        plan[field][key] = value
        if next(plan[field]) == nil then plan[field] = nil end
    else
        plan[field] = value
    end

    plans[boss.id] = next(plan) ~= nil and plan or nil
end

function Plans:GetLength(boss)
    return self.lengths[boss.id]
end

function Plans:SetLength(boss, seconds)
    self.lengths[boss.id] = seconds
end

function Plans:GetTrinket(boss, slot)
    return (self:Get(boss).trinkets or {})[slot]
end

function Plans:SetTrinket(boss, slot, trinket)
    local other = 3 - slot
    local worn = self:GetTrinket(boss, other)
    if trinket and worn and worn.item == trinket.item then
        self:Set(boss, self:GetTrinket(boss, slot), "trinkets", other)
    end
    self:Set(boss, trinket, "trinkets", slot)
end

function Plans:UsesHealthPotion(boss)
    return self:Get(boss).healthPotion or false
end

function Plans:GetPotions()
    return { damage = DAMAGE_POTION, health = HEALTH_POTION }
end

function Plans:SetHealthPotion(boss, wanted)
    self:Set(boss, wanted or nil, "healthPotion")
end

local BANE_MODES = { doom = true, agony = true, skip = true }

-- A plan's bane is nil for auto, one of BANE_MODES, or custom steps such as "agony, 0:30 doom"
function Plans:GetBaneMode(boss)
    local bane = self:Get(boss).bane
    return not bane and "auto" or BANE_MODES[bane] and bane or "custom"
end

function Plans:GetBaneText(boss)
    local plan = self:Get(boss)
    return self:GetBaneMode(boss) == "custom" and plan.bane or (plan.drafts or {}).bane
end

-- Returns false when the mode needs something typed first
function Plans:SetBaneMode(boss, mode)
    local text = self:GetBaneText(boss)
    if mode == "custom" and not (text and ns.ParseBanes(text)) then return false end

    self:Set(boss, text, "drafts", "bane")
    self:Set(boss, mode == "custom" and text or mode ~= "auto" and mode or nil, "bane")
    return true
end

-- Keeps the last steps that could be read while the player is still typing
function Plans:TypeBanes(boss, text)
    text = text:match("^%s*(.-)%s*$")
    self:Set(boss, text ~= "" and text or nil, "drafts", "bane")

    if text == "" then
        self:Set(boss, nil, "bane")
    elseif ns.ParseBanes(text) then
        self:Set(boss, BANE_MODES[text:lower()] and text:lower() or text, "bane")
    end
end

function Plans:GetBanes(boss)
    local mode = self:GetBaneMode(boss)
    if not self.hasBanes or mode == "skip" then return {} end
    if mode == "auto" then return ns.GetAutoBanes(self:GetLength(boss)) end
    return ns.ParseBanes(self:Get(boss).bane) or {}
end

function Plans:SetUses(boss, group, text)
    self:Set(boss, text ~= "" and text ~= DEFAULT_USES and text or nil, "uses", group.key)
end

function Plans:GetModes(boss, group)
    return ReadModes((self:Get(boss).uses or {})[group.key] or DEFAULT_USES)
end

-- What was typed for a mode that is turned off, so turning it back on restores it
function Plans:GetDraft(boss, group, mode)
    return (self:Get(boss).drafts or {})[group.key .. " " .. mode]
end

function Plans:SetDraft(boss, group, mode, text)
    self:Set(boss, text, "drafts", group.key .. " " .. mode)
end

function Plans:TypeMode(boss, group, mode, text)
    local modes = self:GetModes(boss, group)
    modes.skip = nil
    modes[mode] = text:match("^%s*(.-)%s*$")
    self:SetUses(boss, group, WriteModes(ReadModes(WriteModes(modes))))
    self:SetDraft(boss, group, mode, text ~= "" and not self:GetModes(boss, group)[mode] and text or nil)
end

-- Returns false when the mode needs something typed first
function Plans:ToggleMode(boss, group, mode)
    local modes = self:GetModes(boss, group)
    local needsText = mode ~= "pull" and mode ~= "cooldown" and mode ~= "skip"

    if mode == "skip" and not modes.skip then
        for _, name in ipairs(TYPED_MODES) do
            if modes[name] then self:SetDraft(boss, group, name, modes[name]) end
        end
        modes = { skip = true }
    elseif modes[mode] then
        if needsText then self:SetDraft(boss, group, mode, modes[mode]) end
        modes[mode] = nil
    else
        local value = not needsText or self:GetDraft(boss, group, mode)
        if not value then return false end
        if needsText then
            self:TypeMode(boss, group, mode, value)
            return self:GetModes(boss, group)[mode] ~= nil
        end
        modes.skip, modes[mode] = nil, true
    end

    self:SetUses(boss, group, WriteModes(modes))
    return true
end

function Plans:AddCooldown(cooldown)
    self:RemoveCooldown(cooldown)
    table.insert(self.profiles:Active().cooldowns, cooldown)
end

function Plans:RemoveCooldown(cooldown)
    local cooldowns = self.profiles:Active().cooldowns
    for index, other in ipairs(cooldowns) do
        if ns.CooldownKey(other) == ns.CooldownKey(cooldown) then
            table.remove(cooldowns, index)
            break
        end
    end
end

-- Collects cooldowns, leaving out passive items and repeats
local function NewCooldownList()
    local list, seen = {}, {}

    return list, function(cooldown)
        -- The client may not have loaded the item's tooltip when it was picked
        if cooldown.item and cooldown.cooldown == 0 then cooldown.cooldown = ns.Compat.GetItemCooldown(cooldown.item) end

        local key = ns.CooldownKey(cooldown)
        if not cooldown.cooldown or seen[key] then return end
        seen[key] = true
        table.insert(list, cooldown)
    end
end

function Plans:GetCooldowns(boss)
    local cooldowns, Add = NewCooldownList()

    for _, cooldown in ipairs(self.profiles:Active().cooldowns) do Add(cooldown) end
    if not self:UsesHealthPotion(boss) then Add(DAMAGE_POTION) end
    for slot = 1, 2 do
        local trinket = self:GetTrinket(boss, slot)
        if trinket then Add(trinket) end
    end

    return cooldowns
end

-- Everything a boss's plan could use, including trinkets it hasn't picked
function Plans:GetAllCooldowns()
    local cooldowns, Add = NewCooldownList()
    local profile = self.profiles:Active()

    for _, cooldown in ipairs(profile.cooldowns) do Add(cooldown) end
    Add(DAMAGE_POTION)
    for _, owned in ipairs(ns.Compat.GetOwnedTrinkets()) do Add(owned.trinket) end

    local picked = {}
    for _, plan in pairs(profile.plans) do
        for _, trinket in pairs(plan.trinkets or {}) do table.insert(picked, trinket) end
    end
    table.sort(picked, function(a, b) return a.item < b.item end)
    for _, trinket in ipairs(picked) do Add(trinket) end

    return cooldowns
end

local function LengthLabel(seconds)
    if seconds == 0 then return "Use" end
    return seconds % 60 == 0 and seconds / 60 .. "m" or seconds .. "s"
end

function Plans:GetGroupKey(cooldown)
    return (self.profiles:Active().groups or {})[ns.CooldownKey(cooldown)] or tostring(cooldown.cooldown)
end

function Plans:GroupCooldowns(cooldowns)
    local groups, byKey, entries = {}, {}, {}

    for index, cooldown in ipairs(cooldowns) do entries[index] = { cooldown = cooldown, index = index } end
    table.sort(entries, function(a, b)
        if a.cooldown.cooldown ~= b.cooldown.cooldown then return a.cooldown.cooldown < b.cooldown.cooldown end
        return a.index < b.index
    end)

    for _, entry in ipairs(entries) do
        local key, label = self:GetGroupKey(entry.cooldown), LengthLabel(entry.cooldown.cooldown)
        local group = byKey[key]

        if not group then
            group = { key = key, label = label, cooldowns = {} }
            byKey[key] = group
            table.insert(groups, group)
        elseif group.lastLabel ~= label then
            group.label = group.label .. "+" .. label
        end

        group.lastLabel = label
        table.insert(group.cooldowns, entry.cooldown)
    end

    return groups
end

function Plans:GetGroups(boss)
    local groups = self:GroupCooldowns(self:GetCooldowns(boss))
    for _, group in ipairs(groups) do group.uses = (self:Get(boss).uses or {})[group.key] or DEFAULT_USES end
    return groups
end

function Plans:GetAllGroups()
    return self:GroupCooldowns(self:GetAllCooldowns())
end

function Plans:MoveToGroup(cooldown, key)
    local profile = self.profiles:Active()
    local groups = profile.groups or {}
    groups[ns.CooldownKey(cooldown)] = key ~= tostring(cooldown.cooldown) and key or nil
    profile.groups = next(groups) ~= nil and groups or nil
end

-- Every boss keeps using the cooldown when it did before
function Plans:CopyTiming(from, to)
    for _, plan in pairs(self.profiles:Active().plans) do
        if plan.uses then plan.uses[to] = plan.uses[from] end
        for _, mode in ipairs(plan.drafts and TYPED_MODES or {}) do
            plan.drafts[to .. " " .. mode] = plan.drafts[from .. " " .. mode]
        end
    end
end

function Plans:MoveToNewGroup(cooldown)
    local from, used = self:GetGroupKey(cooldown), {}

    for _, group in ipairs(self:GetAllGroups()) do
        used[group.key] = true
        if group.key == from and #group.cooldowns == 1 then return end
    end
    for _, key in pairs(self.profiles:Active().groups or {}) do used[key] = true end

    local key, number = tostring(cooldown.cooldown), 1
    if used[key] then
        while used[CUSTOM_GROUP .. number] do number = number + 1 end
        key = CUSTOM_GROUP .. number
    end

    self:CopyTiming(from, key)
    self:MoveToGroup(cooldown, key)
end

-- The cooldowns to use at each moment of the fight, in order
function Plans:GetMoments(boss)
    local moments, seen = {}, {}

    local function Add(cooldown, moment)
        local key = (moment.when or "") .. " " .. moment.text
        if not seen[key] then
            moment.index, moment.muted, moment.cooldowns = #moments, moment.rank >= RANKS.health, {}
            seen[key] = moment
            table.insert(moments, moment)
        end
        table.insert(seen[key].cooldowns, cooldown)
        return seen[key]
    end

    local banes, pullBane = self:GetBanes(boss), nil
    for index, step in ipairs(banes) do
        local text = ns.DescribeBane(step, banes[index - 1])
        if step.seconds == 0 then
            pullBane = { moment = Add(ns.GetBaneIcon(step), DescribeUse({ kind = "pull" })), text = text }
        else
            Add(ns.GetBaneIcon(step), { when = ns.FormatTime(step.seconds), text = text, rank = RANKS.timed, seconds = step.seconds })
        end
    end

    for _, group in ipairs(self:GetGroups(boss)) do
        local uses, length, planned, onCooldown = ns.ParseUses(group.uses), self:GetLength(boss), {}, false
        for _, use in ipairs(uses) do
            local moment = DescribeUse(use, length)
            if moment.rank == RANKS.pull or moment.rank == RANKS.timed then table.insert(planned, moment.seconds) end
            onCooldown = onCooldown or use.kind == "cooldown"
        end

        for _, use in ipairs(uses) do
            for _, cooldown in ipairs(group.cooldowns) do
                if use.kind ~= "cooldown" or #planned == 0 or cooldown.cooldown == 0 then
                    Add(cooldown, DescribeUse(use, length))
                end
            end
        end
        for _, cooldown in ipairs(onCooldown and group.cooldowns or {}) do
            local ready = cooldown.cooldown > 0 and GetReadyTimes(planned, cooldown.cooldown, length) or {}
            for _, seconds in ipairs(ready) do
                Add(cooldown, { when = ns.FormatTime(seconds), text = "On cooldown", rank = RANKS.timed, seconds = seconds })
            end
        end
    end
    if self:UsesHealthPotion(boss) then Add(HEALTH_POTION, { text = "Save for health", rank = RANKS.health, seconds = 0 }) end

    if pullBane then pullBane.moment.text = pullBane.moment.text .. "  \194\183  " .. pullBane.text end

    table.sort(moments, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.seconds ~= b.seconds then return a.seconds < b.seconds end
        return a.index < b.index
    end)
    return moments
end

-- The rows of icons on the notes, or nil when there is nothing planned
function Plans:Describe(boss)
    if not self:Has(boss) and #self.profiles:Active().cooldowns == 0 and #self:GetBanes(boss) == 0 then return end

    local trinkets = {}
    for slot = 1, 2 do table.insert(trinkets, self:GetTrinket(boss, slot)) end

    local rows = self:GetMoments(boss)
    if #trinkets > 0 then table.insert(rows, 1, { text = "Equip", cooldowns = trinkets, equip = true }) end
    return rows
end
