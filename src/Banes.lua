local _, ns = ...

-- Which bane to keep on a boss, as steps of { bane, seconds, count }.
-- A target holds one bane at a time, and Doom only does damage when it ends.
local DOOM_SECONDS = 60
local KILL_MARGIN = 7

local NAMES = { doom = "Doom", agony = "Agony" }
local ICONS = { doom = { spell = 603 }, agony = { spell = 11713 } }

local function CountDooms(steps)
    for index, step in ipairs(steps) do
        local nextStep = steps[index + 1]
        step.count = step.bane == "doom" and nextStep and math.floor((nextStep.seconds - step.seconds) / DOOM_SECONDS) or 0
    end
    return steps
end

-- As many Dooms as land safely before the kill, then Agony
function ns.GetAutoBanes(length)
    if not length then return {} end

    local dooms = math.max(0, math.floor((length - KILL_MARGIN) / DOOM_SECONDS))
    local steps = { { bane = "agony", seconds = dooms * DOOM_SECONDS } }
    if dooms > 0 then table.insert(steps, 1, { bane = "doom", seconds = 0 }) end
    return CountDooms(steps)
end

-- "agony, 0:30 doom" -> steps, or nil when part of it can't be read
function ns.ParseBanes(text)
    local steps = {}

    for part in text:lower():gmatch("[^,]+") do
        local bane = part:match("doom") or part:match("agony")
        if not bane then return end

        local time = part:gsub(bane, "", 1):gsub("%f[%a]at%f[%A]", "")
        local seconds = ns.ParseTime(time) or #steps == 0 and time:match("^%s*$") and 0
        if not seconds then return end
        table.insert(steps, { bane = bane, seconds = seconds })
    end

    if #steps == 0 then return end
    table.sort(steps, function(a, b) return a.seconds < b.seconds end)
    return CountDooms(steps)
end

function ns.GetBaneIcon(step)
    return ICONS[step.bane]
end

function ns.DescribeBane(step, previous)
    if step.count > 1 then return NAMES[step.bane] .. " x" .. step.count end
    if previous and previous.count > 0 then return NAMES[step.bane] .. " after Doom lands" end
    return NAMES[step.bane]
end
