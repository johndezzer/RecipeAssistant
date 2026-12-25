-- Professions Assistant: the skill each herb and ore needs to be gathered, from
-- Zone Info: Forever by Vaniron (its NODE_SKILL table, the first value).
-- Thank you! The gems and stone found in a vein take the vein's level
-- (Reagents.lua works it out from GatherNodes).
local _, ns = ...
ns.NodeSkill = {
	[2447] = 1, -- Peacebloom
	[765] = 1, -- Silverleaf
	[2449] = 15, -- Earthroot
	[785] = 50, -- Mageroyal
	[2450] = 70, -- Briarthorn
	[3820] = 85, -- Stranglekelp
	[2453] = 100, -- Bruiseweed
	[3355] = 115, -- Wild Steelbloom
	[3369] = 120, -- Grave Moss
	[3356] = 125, -- Kingsblood
	[3357] = 150, -- Liferoot
	[3818] = 160, -- Fadeleaf
	[3821] = 170, -- Goldthorn
	[3358] = 185, -- Khadgar's Whisker
	[3819] = 195, -- Wintersbite
	[4625] = 205, -- Firebloom
	[8831] = 210, -- Purple Lotus
	[8836] = 220, -- Arthas' Tears
	[8838] = 230, -- Sungrass
	[8839] = 235, -- Blindweed
	[8845] = 245, -- Ghost Mushroom
	[8846] = 250, -- Gromsblood
	[13464] = 260, -- Golden Sansam
	[13463] = 270, -- Dreamfoil
	[13465] = 280, -- Mountain Silversage
	[13466] = 285, -- Plaguebloom
	[13467] = 290, -- Icecap
	[13468] = 300, -- Black Lotus
	[248821] = 300, -- Demonsage
	[2770] = 1, -- Copper
	[2771] = 65, -- Tin
	[2775] = 75, -- Silver
	[2772] = 125, -- Iron
	[2776] = 155, -- Gold
	[3858] = 175, -- Mithril
	[7911] = 230, -- Truesilver
	[11370] = 230, -- Dark Iron
	[10620] = 245, -- Thorium
	[248815] = 300, -- Heavy Thorium
	-- not in Zone Info: Forever; the classic game's levels of these veins
	[3340] = 65, -- Incendicite
	[4278] = 75, -- Lesser Bloodstone
	[5833] = 150, -- Indurium
}
