local _, ns = ...

-- Each profile has its own notes, plans and cooldowns, such as one per spec
local Profiles = {}
Profiles.__index = Profiles

local FIRST_PROFILE = "Default"

local function Copy(value)
    if type(value) ~= "table" then return value end

    local copy = {}
    for key, child in pairs(value) do copy[key] = Copy(child) end
    return copy
end

function ns.NewProfiles(char, startingCooldowns)
    local profiles = setmetatable({ char = char, startingCooldowns = startingCooldowns }, Profiles)

    if not char.profiles then
        char.profiles = {}
        profiles:Create(FIRST_PROFILE)
        -- Versions before profiles saved notes here
        char.profiles[FIRST_PROFILE].encounters = char.encounters or {}
        char.encounters = nil
        char.activeProfile = FIRST_PROFILE
    end

    return profiles
end

function Profiles:Active()
    return self.char.profiles[self.char.activeProfile]
end

function Profiles:ActiveName()
    return self.char.activeProfile
end

function Profiles:Get(name)
    return self.char.profiles[name]
end

function Profiles:Names()
    local names = {}
    for name in pairs(self.char.profiles) do table.insert(names, name) end
    table.sort(names)
    return names
end

function Profiles:CanUseName(name)
    return name ~= "" and not self.char.profiles[name]
end

function Profiles:Create(name)
    self.char.profiles[name] = { encounters = {}, plans = {}, cooldowns = Copy(self.startingCooldowns) }
    return self.char.profiles[name]
end

function Profiles:Switch(name)
    self.char.activeProfile = name
end

function Profiles:CopyActive(name)
    self.char.profiles[name] = Copy(self:Active())
    self:Switch(name)
end

function Profiles:RenameActive(name)
    local profile = self:Active()
    self.char.profiles[self:ActiveName()] = nil
    self.char.profiles[name] = profile
    self:Switch(name)
end

function Profiles:DeleteActive()
    self.char.profiles[self:ActiveName()] = nil
    self:Switch(self:Names()[1])
end
