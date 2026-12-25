-- Professions Assistant: the levels of the world's zones, by uiMap (min, max).
-- This client cannot tell them. The classic zones: their usual levels. The
-- zones Forever added (Hyjal, Zephras Isle, Riverglades, Shen'dralas):
-- from Zone Info: Forever by Vaniron, with thanks.
local _, ns = ...
ns.ZoneLevels = {
	-- Eastern Kingdoms
	[1416] = { 30, 40 }, -- Alterac Mountains
	[1417] = { 30, 40 }, -- Arathi Highlands
	[1418] = { 35, 45 }, -- Badlands
	[1419] = { 45, 55 }, -- Blasted Lands
	[1428] = { 50, 58 }, -- Burning Steppes
	[1430] = { 55, 60 }, -- Deadwind Pass
	[1426] = { 1, 10 },  -- Dun Morogh
	[1431] = { 18, 30 }, -- Duskwood
	[1423] = { 53, 60 }, -- Eastern Plaguelands
	[1429] = { 1, 10 },  -- Elwynn Forest
	[1424] = { 20, 30 }, -- Hillsbrad Foothills
	[1432] = { 10, 20 }, -- Loch Modan
	[1433] = { 15, 25 }, -- Redridge Mountains
	[1427] = { 43, 50 }, -- Searing Gorge
	[1421] = { 10, 20 }, -- Silverpine Forest
	[1434] = { 30, 45 }, -- Stranglethorn Vale
	[1435] = { 35, 45 }, -- Swamp of Sorrows
	[1425] = { 40, 50 }, -- The Hinterlands
	[1420] = { 1, 10 },  -- Tirisfal Glades
	[1436] = { 10, 20 }, -- Westfall
	[1422] = { 51, 58 }, -- Western Plaguelands
	[1437] = { 20, 30 }, -- Wetlands
	-- Kalimdor
	[1440] = { 18, 30 }, -- Ashenvale
	[1447] = { 45, 55 }, -- Azshara
	[1439] = { 10, 20 }, -- Darkshore
	[1443] = { 30, 40 }, -- Desolace
	[1411] = { 1, 10 },  -- Durotar
	[1445] = { 35, 45 }, -- Dustwallow Marsh
	[1448] = { 48, 55 }, -- Felwood
	[1444] = { 40, 50 }, -- Feralas
	[1450] = { 1, 60 },  -- Moonglade
	[1412] = { 1, 10 },  -- Mulgore
	[1451] = { 55, 60 }, -- Silithus
	[1442] = { 15, 27 }, -- Stonetalon Mountains
	[1446] = { 40, 50 }, -- Tanaris
	[1438] = { 1, 10 },  -- Teldrassil
	[1413] = { 10, 25 }, -- The Barrens
	[1441] = { 25, 35 }, -- Thousand Needles
	[1449] = { 48, 55 }, -- Un'Goro Crater
	[1452] = { 55, 60 }, -- Winterspring
	-- Forever's own (Zone Info: Forever)
	[2482] = { 60, 60 }, -- Hyjal
	[2521] = { 1, 12 },  -- Zephras Isle
	[2548] = { 35, 45 }, -- Riverglades
	[2652] = { 35, 45 }, -- Shen'dralas
}
