-- A fake WoW client for running the addon headlessly under busted.
--
-- Each call to wow.load() builds a fresh global environment, fills it with fake
-- versions of the WoW APIs the addon uses, and loads the addon's files in .toc
-- order. Nothing leaks between tests, so each test can pick a different client.

local widgets = require("spec.helpers.widgets")

local wow = {}

local ADDON_NAME = "RaidNotes"
local SRC_DIR = "src/"

wow.clients = {
    { name = "Era", interface = 11509, raidSet = "vanilla" },
    { name = "TBC Anniversary", interface = 20506, raidSet = "tbc" },
    { name = "Wrath", interface = 30405, raidSet = "wrath" },
    { name = "Cata", interface = 40402, raidSet = "cata" },
    { name = "Mists", interface = 50504, raidSet = "mists" },
    -- Hides enemy units from addons
    { name = "Forever", interface = 16001, raidSet = "forever", secrets = true, tooltipInfo = true },
}

function wow.client(name)
    for _, client in ipairs(wow.clients) do
        if client.name == name then return client end
    end

    error("unknown client " .. name)
end

local function strsplit(delimiter, s)
    local parts = {}
    for part in (s .. delimiter):gmatch("(.-)%" .. delimiter) do table.insert(parts, part) end
    return unpack(parts)
end

-- Tainted code may pass a secret around but not look at it
local function SecretValue()
    local function forbidden() error("attempt to use a secret value", 2) end
    return setmetatable({}, { __index = forbidden, __concat = forbidden, __eq = forbidden, __lt = forbidden })
end

local function ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            target[key] = ApplyDefaults(target[key] or {}, value)
        elseif target[key] == nil then
            target[key] = value
        end
    end

    return target
end

local function FakeLibStub(game)
    local AceAddon = {}

    function AceAddon.NewAddon()
        local addon = {}

        function addon:RegisterChatCommand(command, method)
            game.slashCommands[command] = function(input) self[method](self, input) end
        end

        game.addon = addon
        return addon
    end

    local AceDB = {
        New = function(_, _, defaults) return ApplyDefaults(game.savedVariables, defaults) end,
    }

    local DataBroker = {
        NewDataObject = function(_, _, object)
            game.launcher = object
            return object
        end,
    }

    local Icon = {
        Register = function(_, _, _, saved) game.minimapButtonShown = not saved.hide end,
        Show = function() game.minimapButtonShown = true end,
        Hide = function() game.minimapButtonShown = false end,
    }

    local libs = {
        ["AceAddon-3.0"] = AceAddon,
        ["AceDB-3.0"] = AceDB,
        ["LibDataBroker-1.1"] = DataBroker,
        ["LibDBIcon-1.0"] = Icon,
    }

    return function(major) return assert(libs[major], "fake LibStub has no " .. major) end
end

local function FakeGameApis(game, client)
    local api = {
        STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF",
        UISpecialFrames = {},
        strsplit = strsplit,
    }

    api.UIParent = widgets.Create("Frame")
    api.UIParent:SetSize(1920, 1080)

    function api.CreateFrame(frameType, name, parent)
        local frame = widgets.Create(frameType, parent)
        frame.name = name
        table.insert(game.frames, frame)
        if name then api[name] = frame end

        if frameType == "GameTooltip" then
            frame.itemTooltips = game.itemTooltips
            for line = 1, 10 do
                api[name .. "TextLeft" .. line] = { GetText = function() return frame.lines[line] end }
            end
        end

        return frame
    end

    function api.GetBuildInfo() return "1.0.0", "1", "Jan 1 2026", client.interface end

    function api.GetInstanceInfo()
        local instance = game.instance
        return "", instance.type, instance.difficultyID, "", instance.maxPlayers, 0, false, instance.id
    end

    function api.UnitExists() return game.target ~= nil end
    function api.UnitIsDead() return game.target.dead or false end

    function api.UnitGUID()
        if client.secrets then return SecretValue() end
        if game.target.player then return "Player-1-0000ABCD" end
        return ("Creature-0-1-%d-1-%d-0000000001"):format(game.instance.id, game.target.npcID)
    end

    function api.issecretvalue(value)
        return type(value) == "table" and (getmetatable(value) or {}).__concat ~= nil
    end

    api.C_Secrets = { HasSecretRestrictions = function() return client.secrets or false end }

    api.C_RaidLocks = {
        IsEncounterComplete = function(mapID, encounterID, difficultyID)
            return game.lockouts[("%d:%d:%d"):format(mapID, difficultyID, encounterID)] or false
        end,
    }

    function api.UnitClass() return game.class, game.class end
    function api.UnitRace() return game.race, game.race end

    function api.GetCursorInfo()
        if game.cursor then return unpack(game.cursor) end
    end
    function api.ClearCursor() game.cursor = nil end

    function api.GetSpellBaseCooldown(spellID) return (game.spellCooldowns[spellID] or 0) * 1000, 1500 end
    api.C_Spell = {
        GetSpellTexture = function(spellID) return spellID end,
        DoesSpellExist = function(spellID) return spellID ~= 1225228 or client.name == "Forever" end,
    }
    api.C_Item = {
        GetItemIconByID = function(itemID)
            if itemID ~= 250937 or client.name == "Forever" then return itemID end
        end,
        -- Every fake item in a bag or worn is a trinket, unless game.otherItems has it
        GetItemInfoInstant = function(itemID)
            return itemID, "", "", game.otherItems[itemID] and "INVTYPE_CHEST" or "INVTYPE_TRINKET"
        end,
        GetItemNameByID = function(itemID) return game.itemNames[itemID] end,
        RequestLoadItemDataByID = function() end,
        GetItemSpell = function(itemID)
            for _, line in ipairs(game.itemTooltips[itemID] or {}) do
                if line:find("^Use:") then return "Use", 1 end
            end
        end,
    }

    api.C_Container = {
        GetContainerNumSlots = function(bag) return bag == 1 and #game.bag or 0 end,
        GetContainerItemID = function(_, slot) return game.bag[slot] end,
    }
    function api.GetInventoryItemID(_, slot) return game.worn[slot] end

    if client.tooltipInfo then
        api.C_TooltipInfo = {
            GetItemByID = function(itemID)
                local lines = {}
                for index, text in ipairs(game.itemTooltips[itemID] or {}) do lines[index] = { leftText = text } end
                return { lines = lines }
            end,
        }
    end

    api.date = os.date
    api.C_Map = { GetBestMapForUnit = function() return game.mapID end }
    function api.GetSubZoneText() return game.subzone end

    function api.RequestRaidInfo() game.raidInfoRequests = game.raidInfoRequests + 1 end

    function api.print(...)
        local line = table.concat({ ... }, " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        table.insert(game.output, line)
    end

    return api
end

local function TocFiles()
    local files = {}

    for line in io.lines(SRC_DIR .. ADDON_NAME .. ".toc") do
        line = line:gsub("%s+$", ""):gsub("\\", "/")
        -- Libraries come from Embeds.xml; the fakes above stand in for them
        if line:match("%.lua$") and not line:match("^#") then table.insert(files, line) end
    end

    return files
end

-- Load the addon into a fresh fake client. Returns a game object for driving it.
-- savedDb, if given, is { char = ..., profile = ... } from an earlier session.
function wow.load(client, savedDb, player)
    if type(client) == "string" then client = wow.client(client) end

    local game = {
        client = client,
        frames = {},
        output = {},
        slashCommands = {},
        savedVariables = savedDb or {},
        instance = { id = 1, type = "none", difficultyID = 0, maxPlayers = 0 },
        lockouts = {},
        raidInfoRequests = 0,
        subzone = "",
        class = player and player.class or "WARRIOR",
        race = player and player.race or "Human",
        spellCooldowns = {},
        itemNames = {},
        itemTooltips = {},
        otherItems = {},
        bag = {},
        worn = {},
    }

    local env = FakeGameApis(game, client)
    env.GameTooltip = widgets.Create("GameTooltip")
    env.GameTooltip.itemTooltips = game.itemTooltips
    env.LibStub = FakeLibStub(game)
    env._G = env
    setmetatable(env, { __index = _G })
    game.env = env

    local ns = {}
    for _, file in ipairs(TocFiles()) do
        local chunk = assert(loadfile(SRC_DIR .. file))
        setfenv(chunk, env)
        chunk(ADDON_NAME, ns)
    end

    game.ns = ns
    game.addon:OnInitialize()
    game.raidSet = game.addon.raidSet

    function game:fire(event, ...)
        for _, frame in ipairs(self.frames) do
            if frame.events[event] then frame.scripts.OnEvent(frame, event, ...) end
        end
    end

    function game:zone(instanceID, difficultyID, maxPlayers)
        self.instance = { id = instanceID, type = "raid", difficultyID = difficultyID or 1, maxPlayers = maxPlayers or 40 }
        self:fire("PLAYER_ENTERING_WORLD")
    end

    function game:leave()
        self.instance = { id = 1, type = "none", difficultyID = 0, maxPlayers = 0 }
        self:fire("PLAYER_ENTERING_WORLD")
    end

    function game:walk(subzone, mapID)
        self.subzone, self.mapID = subzone, mapID
        self:fire("ZONE_CHANGED_INDOORS")
    end

    function game:pull(encounterID) self:fire("ENCOUNTER_START", encounterID, "", 1, 40) end
    function game:kill(encounterID) self:fire("ENCOUNTER_END", encounterID, "", 1, 40, 1) end
    function game:wipe(encounterID) self:fire("ENCOUNTER_END", encounterID, "", 1, 40, 0) end

    function game:targetNpc(npcID, dead)
        self.target = { npcID = npcID, dead = dead }
        self:fire("PLAYER_TARGET_CHANGED")
    end

    function game:lock(raidID, encounterID, difficultyID)
        self.lockouts[("%d:%d:%d"):format(raidID, difficultyID or 1, encounterID)] = true
    end

    function game:holdItem(itemID) self.cursor = { "item", itemID, "" } end
    function game:holdSpell(spellID) self.cursor = { "spell", 1, "spell", spellID } end

    function game:slash(input) self.slashCommands.raidnotes(input) end

    function game:boss(encounterID) return self.raidSet:GetBossByEncounter(encounterID) end

    -- The title of the notes on screen, or nil when they are hidden
    function game:showing()
        local view = self.addon:GetView()
        assert(self.addon.overlay:IsShown() == (view ~= nil), "the overlay is out of date")
        return view and view.title
    end

    return game
end

return wow
