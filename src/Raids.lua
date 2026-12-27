local _, ns = ...

local RaidSet = {}
RaidSet.__index = RaidSet

function RaidSet:GetRaid(raidID)
    return self.raidsByID[raidID]
end

function RaidSet:GetBossByEncounter(encounterID)
    return self.bossesByEncounter[encounterID]
end

local MOB_TYPES = {
    [1084] = "Dragonkin",
    [3337] = "Humanoid",
    [3338] = "Elemental",
    [3339] = "Giant, Humanoid, Dragonkin",
    [3340] = "Humanoid, Beast",
    [3341] = "Humanoid",
    [3342] = "Humanoid",
    [3343] = "Humanoid",
    [3344] = "Elemental",
    [3345] = "Undead",
    [3346] = "Undead",
    [3347] = "Humanoid",
    [3348] = "Dragonkin",
    [3349] = "Humanoid",
    [3483] = "Elemental",
    [3484] = "Giant",
    [3485] = "Demon",
    [3486] = "Humanoid",
    [3487] = "Humanoid",
    [3488] = "Demon",
    [3489] = "Beast",
    [3490] = "Humanoid",
    [3491] = "Beast",
}

local function Boss(encounterIDs, name, ...)
    if type(encounterIDs) == "number" then encounterIDs = { encounterIDs } end

    -- Notes are saved under the first ID. The rest are what other clients call the same fight.
    local boss = { id = encounterIDs[1], encounterIDs = encounterIDs, name = name, npcs = {} }
    boss.mobType = MOB_TYPES[boss.id]
    for _, npcID in ipairs({ ... }) do boss.npcs[npcID] = true end

    return boss
end

local function Raid(id, name, bosses)
    return { id = id, name = name, bosses = bosses }
end

local function NewRaidSet(raids)
    local set = setmetatable({ raids = raids, raidsByID = {}, bossesByEncounter = {} }, RaidSet)

    for _, raid in ipairs(raids) do
        set.raidsByID[raid.id] = raid

        for index, boss in ipairs(raid.bosses) do
            boss.raid = raid
            boss.index = index
            for _, encounterID in ipairs(boss.encounterIDs) do set.bossesByEncounter[encounterID] = boss end
        end
    end

    return set
end

local function Onyxia()
    return Raid(249, "Onyxia's Lair", { Boss(1084, "Onyxia", 10184) })
end

local function Naxxramas()
    return Raid(533, "Naxxramas", {
        Boss(1107, "Anub'Rekhan", 15956),
        Boss(1110, "Grand Widow Faerlina", 15953, 16505, 16506),
        Boss(1116, "Maexxna", 15952),
        Boss(1118, "Patchwerk", 16028),
        Boss(1111, "Grobbulus", 15931),
        Boss(1108, "Gluth", 15932),
        Boss(1120, "Thaddius", 15928, 15929, 15930),
        Boss(1117, "Noth the Plaguebringer", 15954),
        Boss(1112, "Heigan the Unclean", 15936),
        Boss(1115, "Loatheb", 16011),
        Boss(1113, "Instructor Razuvious", 16061, 16803),
        Boss(1109, "Gothik the Harvester", 16060),
        Boss(1121, "The Four Horsemen", 16062, 16063, 16064, 16065, 30549),
        Boss(1119, "Sapphiron", 15989),
        Boss(1114, "Kel'Thuzad", 15990),
    })
end

ns.RaidSets = {
    forever = NewRaidSet({
        Raid(3052, "The Barrow Deeps", {
            Boss(3491, "Chillhowl", 259867),
            Boss(3489, "Khalith the Dreadspinner", 259902, 271308),
            Boss(3484, "Amethrax", 259907),
            Boss(3486, "Elder Tangleclaw", 259904),
            Boss(3483, "Well of Sorrow", 259866),
            Boss(3485, "Ravus and Darlissa", 259905, 259906),
            Boss(3487, "Del'lynar Songwood", 259911),
            Boss(3490, "Sonya Darkhallow", 259912),
            Boss(3488, "Umbrinoth", 259913),
        }),
        Raid(2981, "Hyjal Summit", {
            Boss(3337, "Bandalar, Summit Guardian", 249790),
            Boss(3338, "Old Gloomlurker", 250070, 265113),
            Boss(3345, "Gharalis the Abyssal", 250075),
            Boss(3346, "Kathris the Haunted", 250077),
            Boss(3344, "Ancient of Decay", 250076),
            Boss(3339, "Time-Lost Battalion", 250080, 250081, 261790),
            Boss(3340, "Sylvestris and Stormwraith", 257638, 250071),
            Boss(3341, "Priestess of the Eclipse", 249787),
            Boss(3342, "The Restoration of Ala'ro", 253861, 250073, 254160, 254161),
            Boss(3343, "Tracker Stillwind", 250074),
            Boss(3347, "Council of Thorns", 250082, 250083, 250084, 250085),
            Boss(3348, "Nythus the Dreambound", 250078),
            Boss(3349, "The Wild King", 250079),
        }),
        Onyxia(),
    }),

    vanilla = NewRaidSet({
        Raid(409, "Molten Core", {
            Boss(663, "Lucifron", 12118),
            Boss(664, "Magmadar", 11982),
            Boss(665, "Gehennas", 12259),
            Boss(666, "Garr", 12057),
            Boss(668, "Baron Geddon", 12056),
            Boss(667, "Shazzrah", 12264),
            Boss(669, "Sulfuron Harbinger", 12098),
            Boss(670, "Golemagg the Incinerator", 11988),
            Boss(671, "Majordomo Executus", 12018, 11663, 11664),
            Boss(672, "Ragnaros", 11502),
        }),
        Onyxia(),
        Raid(469, "Blackwing Lair", {
            Boss(610, "Razorgore the Untamed", 12435, 12557),
            Boss(611, "Vaelastrasz the Corrupt", 13020),
            Boss(612, "Broodlord Lashlayer", 12017),
            Boss(613, "Firemaw", 11983),
            Boss(614, "Ebonroc", 14601),
            Boss(615, "Flamegor", 11981),
            Boss(616, "Chromaggus", 14020),
            Boss(617, "Nefarian", 11583, 10162),
        }),
        Raid(309, "Zul'Gurub", {
            Boss(785, "High Priestess Jeklik", 14517),
            Boss(784, "High Priest Venoxis", 14507),
            Boss(786, "High Priestess Mar'li", 14510),
            Boss(787, "Bloodlord Mandokir", 11382, 14988),
            Boss(788, "Edge of Madness", 15082, 15083, 15084, 15085),
            Boss(789, "High Priest Thekal", 14509, 11347, 11348),
            Boss(790, "Gahz'ranka", 15114),
            Boss(791, "High Priestess Arlokk", 14515),
            Boss(792, "Jin'do the Hexxer", 11380),
            Boss(793, "Hakkar", 14834),
        }),
        Raid(509, "Ruins of Ahn'Qiraj", {
            Boss(718, "Kurinnaxx", 15348),
            Boss(719, "General Rajaxx", 15341, 15471),
            Boss(720, "Moam", 15340),
            Boss(721, "Buru the Gorger", 15370),
            Boss(722, "Ayamiss the Hunter", 15369),
            Boss(723, "Ossirian the Unscarred", 15339),
        }),
        Raid(531, "Temple of Ahn'Qiraj", {
            Boss(709, "The Prophet Skeram", 15263),
            Boss(710, "Silithid Royalty", 15543, 15544, 15511),
            Boss(711, "Battleguard Sartura", 15516, 15984),
            Boss(712, "Fankriss the Unyielding", 15510),
            Boss(713, "Viscidus", 15299),
            Boss(714, "Princess Huhuran", 15509),
            Boss(715, "Twin Emperors", 15275, 15276),
            Boss(716, "Ouro", 15517),
            Boss(717, "C'Thun", 15727, 15589),
        }),
        Naxxramas(),
    }),

    tbc = NewRaidSet({
        Raid(532, "Karazhan", {
            Boss({ 652, 2444 }, "Attumen the Huntsman", 16151, 15550, 16152),
            Boss({ 653, 2445 }, "Moroes", 15687, 19875, 19874, 19872, 17007, 19876, 19873),
            Boss({ 654, 2446 }, "Maiden of Virtue", 16457),
            Boss({ 655, 2447 }, "Opera Event", 17533, 17534, 17521, 17603, 18168, 17535, 17548, 17543, 17547, 17546),
            Boss({ 656, 2448 }, "The Curator", 15691),
            Boss({ 657, 2449 }, "Terestian Illhoof", 15688),
            Boss({ 658, 2450 }, "Shade of Aran", 16524),
            Boss({ 659, 2451 }, "Netherspite", 15689),
            Boss({ 660, 2452 }, "Chess Event", 21752, 21684),
            Boss({ 661, 2453 }, "Prince Malchezaar", 15690),
            Boss({ 662, 2454 }, "Nightbane", 17225),
        }),
        Raid(565, "Gruul's Lair", {
            Boss({ 649, 2455 }, "High King Maulgar", 18831, 18832, 18834, 18835, 18836),
            Boss({ 650, 2456 }, "Gruul the Dragonkiller", 19044),
        }),
        Raid(544, "Magtheridon's Lair", {
            Boss({ 651, 2457 }, "Magtheridon", 17257, 17256),
        }),
        Raid(548, "Serpentshrine Cavern", {
            Boss({ 623, 2458 }, "Hydross the Unstable", 21216),
            Boss({ 624, 2459 }, "The Lurker Below", 21217),
            Boss({ 625, 2460 }, "Leotheras the Blind", 21215),
            Boss({ 626, 2461 }, "Fathom-Lord Karathress", 21214, 21966, 21965, 21964),
            Boss({ 627, 2462 }, "Morogrim Tidewalker", 21213),
            Boss({ 628, 2463 }, "Lady Vashj", 21212),
        }),
        Raid(550, "Tempest Keep", {
            Boss({ 730, 2464 }, "Al'ar", 19514),
            Boss({ 731, 2465 }, "Void Reaver", 19516),
            Boss({ 732, 2466 }, "High Astromancer Solarian", 18805),
            Boss({ 733, 2467 }, "Kael'thas Sunstrider", 19622, 20064, 20063, 20062, 20060),
        }),
        Raid(534, "Hyjal Summit", {
            Boss({ 618, 2468 }, "Rage Winterchill", 17767),
            Boss({ 619, 2469 }, "Anetheron", 17808),
            Boss({ 620, 2470 }, "Kaz'rogal", 17888),
            Boss({ 621, 2471 }, "Azgalor", 17842),
            Boss({ 622, 2472 }, "Archimonde", 17968),
        }),
        Raid(564, "Black Temple", {
            Boss({ 601, 2473 }, "High Warlord Naj'entus", 22887),
            Boss({ 602, 2474 }, "Supremus", 22898),
            Boss({ 603, 2475 }, "Shade of Akama", 23191, 22841),
            Boss({ 604, 2476 }, "Teron Gorefiend", 22871),
            Boss({ 605, 2477 }, "Gurtogg Bloodboil", 22948),
            Boss({ 606, 2478 }, "Reliquary of Souls", 23420, 23419, 23418),
            Boss({ 607, 2479 }, "Mother Shahraz", 22947),
            Boss({ 608, 2480 }, "The Illidari Council", 22951, 22952, 22949, 22950),
            Boss({ 609, 2481 }, "Illidan Stormrage", 22917, 23089),
        }),
        Raid(568, "Zul'Aman", {
            Boss({ 1190, 2483 }, "Nalorakk", 23576),
            Boss({ 1189, 2482 }, "Akil'zon", 23574),
            Boss({ 1191, 2484 }, "Jan'alai", 23578),
            Boss({ 1192, 2485 }, "Halazzi", 23577),
            Boss({ 1193, 2486 }, "Hex Lord Malacrass", 24239),
            Boss({ 1194, 2487 }, "Zul'jin", 23863),
        }),
        Raid(580, "Sunwell Plateau", {
            Boss({ 724, 2488 }, "Kalecgos", 24850, 24892),
            Boss({ 725, 2489 }, "Brutallus", 24882),
            Boss({ 726, 2490 }, "Felmyst", 25038),
            Boss({ 727, 2491 }, "The Eredar Twins", 25166, 25165),
            Boss({ 728, 2492 }, "M'uru", 25741, 25840),
            Boss({ 729, 2493 }, "Kil'jaeden", 25315, 25588),
        }),
    }),

    wrath = NewRaidSet({
        Naxxramas(),
        Raid(615, "The Obsidian Sanctum", {
            Boss(1090, "Sartharion", 28860, 30449, 30451, 30452),
        }),
        Raid(616, "The Eye of Eternity", {
            Boss(1094, "Malygos", 28859),
        }),
        Raid(624, "Vault of Archavon", {
            Boss({ 772, 1126 }, "Archavon the Stone Watcher", 31125),
            Boss({ 774, 1127 }, "Emalon the Storm Watcher", 33993),
            Boss({ 776, 1128 }, "Koralon the Flame Watcher", 35013),
            Boss({ 885, 1129 }, "Toravon the Ice Watcher", 38433),
        }),
        Raid(603, "Ulduar", {
            Boss({ 744, 1132 }, "Flame Leviathan", 33113),
            Boss({ 746, 1139 }, "Razorscale", 33186, 33210),
            Boss({ 745, 1136 }, "Ignis the Furnace Master", 33118),
            Boss({ 747, 1142 }, "XT-002 Deconstructor", 33293),
            Boss({ 748, 1140 }, "Assembly of Iron", 32867, 32927, 32857),
            Boss({ 757, 1130 }, "Algalon the Observer", 32871),
            Boss({ 749, 1137 }, "Kologarn", 32930),
            Boss({ 750, 1131 }, "Auriaya", 33515),
            Boss({ 751, 1135 }, "Hodir", 32845),
            Boss({ 752, 1141 }, "Thorim", 32865),
            Boss({ 753, 1133 }, "Freya", 32906),
            Boss({ 754, 1138 }, "Mimiron", 33350, 33432, 33651, 33670),
            Boss({ 755, 1134 }, "General Vezax", 33271),
            Boss({ 756, 1143 }, "Yogg-Saron", 33288, 33134),
        }),
        Raid(649, "Trial of the Crusader", {
            Boss({ 629, 1088 }, "Northrend Beasts", 34796, 34799, 35144, 34797),
            Boss({ 633, 1087 }, "Lord Jaraxxus", 34780),
            Boss({ 637, 1086 }, "Faction Champions",
                34460, 34461, 34463, 34465, 34466, 34467, 34468, 34469, 34470, 34471, 34472, 34473, 34474, 34475,
                34441, 34444, 34445, 34447, 34448, 34449, 34450, 34451, 34453, 34454, 34455, 34456, 34458, 34459),
            Boss({ 641, 1089 }, "Val'kyr Twins", 34496, 34497),
            Boss({ 645, 1085 }, "Anub'arak", 34564),
        }),
        Onyxia(),
        Raid(631, "Icecrown Citadel", {
            Boss({ 845, 1101 }, "Lord Marrowgar", 36612),
            Boss({ 846, 1100 }, "Lady Deathwhisper", 36855),
            Boss({ 847, 1099 }, "Gunship Battle", 37184, 37540, 37215),
            Boss({ 848, 1096 }, "Deathbringer Saurfang", 37813),
            Boss({ 849, 1097 }, "Festergut", 36626),
            Boss({ 850, 1104 }, "Rotface", 36627),
            Boss({ 851, 1102 }, "Professor Putricide", 36678),
            Boss({ 852, 1095 }, "Blood Prince Council", 37970, 37972, 37973),
            Boss({ 853, 1103 }, "Blood-Queen Lana'thel", 37955),
            Boss({ 854, 1098 }, "Valithria Dreamwalker", 36789),
            Boss({ 855, 1105 }, "Sindragosa", 36853, 37533, 37534),
            Boss({ 856, 1106 }, "The Lich King", 36597),
        }),
        Raid(724, "The Ruby Sanctum", {
            Boss({ 887, 1150 }, "Halion", 39863, 40142),
        }),
    }),

    cata = NewRaidSet({
        Raid(669, "Blackwing Descent", {
            Boss(1027, "Omnotron Defense System", 42166, 42179, 42178, 42180),
            Boss(1024, "Magmaw", 41570, 42347),
            Boss(1022, "Atramedes", 41442),
            Boss(1023, "Chimaeron", 43296),
            Boss(1025, "Maloriak", 41378),
            Boss(1026, "Nefarian", 41270, 41376),
        }),
        Raid(671, "The Bastion of Twilight", {
            Boss(1030, "Halfus Wyrmbreaker", 44600),
            Boss(1032, "Valiona and Theralion", 45992, 45993),
            Boss(1028, "Ascendant Council", 43686, 43687, 43688, 43689, 43735),
            Boss(1029, "Cho'gall", 43324),
            Boss({ 1082, 1083 }, "Sinestra", 45213),
        }),
        Raid(754, "Throne of the Four Winds", {
            Boss(1035, "Conclave of Wind", 45870, 45871, 45872),
            Boss(1034, "Al'Akir", 46753),
        }),
        Raid(757, "Baradin Hold", {
            Boss(1033, "Argaloth", 47120),
            Boss(1250, "Occu'thar", 52363),
            Boss(1332, "Alizabal", 55869),
        }),
        Raid(720, "Firelands", {
            Boss(1197, "Beth'tilac", 52498),
            Boss(1204, "Lord Rhyolith", 52577, 53087, 52558),
            Boss(1206, "Alysrazor", 52530),
            Boss(1205, "Shannox", 53691, 53695, 53694),
            Boss(1200, "Baleroc", 53494),
            Boss(1185, "Majordomo Staghelm", 52571),
            Boss(1203, "Ragnaros", 52409),
        }),
        Raid(967, "Dragon Soul", {
            Boss(1292, "Morchok", 55265),
            Boss(1294, "Warlord Zon'ozz", 55308),
            Boss(1295, "Yor'sahj the Unsleeping", 55312),
            Boss(1296, "Hagara the Stormbinder", 55689),
            Boss(1297, "Ultraxion", 55294),
            Boss(1298, "Warmaster Blackhorn", 56781, 56427),
            Boss(1291, "Spine of Deathwing", 53879),
            Boss(1299, "Madness of Deathwing", 56173),
        }),
    }),

    mists = NewRaidSet({
        Raid(1008, "Mogu'shan Vaults", {
            Boss(1395, "The Stone Guard", 60051, 60047, 60043, 59915),
            Boss(1390, "Feng the Accursed", 60009),
            Boss(1434, "Gara'jal the Spiritbinder", 60143),
            Boss(1436, "The Spirit Kings", 60701, 61421, 60708, 61429, 60709, 61423, 60710, 61427),
            Boss(1500, "Elegon", 60410),
            Boss(1407, "Will of the Emperor", 60399, 60400),
        }),
        Raid(1009, "Heart of Fear", {
            Boss(1507, "Imperial Vizier Zor'lok", 62980),
            Boss(1504, "Blade Lord Ta'yak", 62543),
            Boss(1463, "Garalon", 63191, 63053),
            Boss(1498, "Wind Lord Mel'jarak", 62397),
            Boss(1499, "Amber-Shaper Un'sok", 62511),
            Boss(1501, "Grand Empress Shek'zeer", 62837),
        }),
        Raid(996, "Terrace of Endless Spring", {
            Boss(1409, "Protectors of the Endless", 60583, 60585, 60586),
            Boss(1505, "Tsulong", 62442),
            Boss(1506, "Lei Shi", 62983),
            Boss(1431, "Sha of Fear", 60999),
        }),
        Raid(1098, "Throne of Thunder", {
            Boss(1577, "Jin'rokh the Breaker", 69465),
            Boss(1575, "Horridon", 68476, 69374),
            Boss(1570, "Council of Elders", 69132, 69131, 69134, 69078),
            Boss(1565, "Tortos", 67977),
            Boss(1578, "Megaera", 70248, 70212, 70235, 70247, 68065),
            Boss(1573, "Ji-Kun", 69712),
            Boss(1572, "Durumu the Forgotten", 68036),
            Boss(1574, "Primordius", 69017),
            Boss(1576, "Dark Animus", 69427),
            Boss(1559, "Iron Qon", 68078, 68079, 68080, 68081),
            Boss(1560, "Twin Consorts", 68905, 68904),
            Boss(1579, "Lei Shen", 68397),
            Boss({ 1580, 1581 }, "Ra-den", 69473),
        }),
        Raid(1136, "Siege of Orgrimmar", {
            Boss(1602, "Immerseus", 71543),
            Boss(1598, "The Fallen Protectors", 71475, 71479, 71480),
            Boss(1624, "Norushen", 72276, 71967),
            Boss(1604, "Sha of Pride", 71734),
            Boss(1622, "Galakras", 72249),
            Boss(1600, "Iron Juggernaut", 71466),
            Boss(1606, "Kor'kron Dark Shaman", 71859, 71858),
            Boss(1603, "General Nazgrim", 71515),
            Boss(1595, "Malkorok", 71454),
            Boss(1594, "Spoils of Pandaria", 73152, 73720, 71512),
            Boss(1599, "Thok the Bloodthirsty", 71529),
            Boss(1601, "Siegecrafter Blackfuse", 71504, 72981),
            Boss(1593, "Paragons of the Klaxxi", 71161, 71157, 71156, 71155, 71160, 71154, 71152, 71158, 71153),
            Boss(1623, "Garrosh Hellscream", 71865),
        }),
    }),
}
