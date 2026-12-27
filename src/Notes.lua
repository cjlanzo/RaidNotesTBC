local _, ns = ...

local Notes = {}
Notes.__index = Notes

function ns.NewNotes(char, profiles)
    return setmetatable({ char = char, profiles = profiles }, Notes)
end

function Notes:Get(boss)
    local saved = self.profiles:Active().encounters[boss.id] or {}
    return { trash = saved.trash or "", boss = saved.boss or "" }
end

function Notes:Set(boss, field, text)
    local notes = self:Get(boss)
    notes[field] = text

    self.profiles:Active().encounters[boss.id] = (notes.trash ~= "" or notes.boss ~= "") and notes or nil
end

function Notes:HasAny(boss)
    return self.profiles:Active().encounters[boss.id] ~= nil
end

function Notes:GetOrder(raid)
    local saved = self.char.raidOrder[raid.id] or {}
    local bosses = {}
    for index, boss in ipairs(raid.bosses) do bosses[index] = boss end

    -- Older versions could save the same number twice and left out defaults
    table.sort(bosses, function(a, b)
        local orderA, orderB = saved[a.id] or a.index, saved[b.id] or b.index
        if orderA ~= orderB then return orderA < orderB end
        return a.index < b.index
    end)

    return bosses
end

function Notes:Move(boss, delta)
    local bosses = self:GetOrder(boss.raid)

    for index, other in ipairs(bosses) do
        if other == boss then
            local target = index + delta
            if target < 1 or target > #bosses then return end

            table.remove(bosses, index)
            table.insert(bosses, target, boss)
            break
        end
    end

    local order = {}
    for index, other in ipairs(bosses) do order[other.id] = index end
    self.char.raidOrder[boss.raid.id] = order
end
