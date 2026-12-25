# Professions Assistant: the mobs cloth drops from, by faction (QuestieDB's npc
# data, factions.json made by factions.py) and level. Writes Data/ClothMobs.lua.
import json, sys, re
fac = json.load(open(sys.argv[1]))
HUMANOID = {17,27,34,54,45,18,40,67,89,74,28,37,107,82,59,152,24,514,26,25,47,554,63,87,39,109,134,130,655,
            795,20,119,654,61,62,46,70,30,51,131,414,19,230,111,133,132,154,95,233,21}
DEMON = {90,1434,128}
TIERS = [  # item, name, lowest max level, highest max level, factions
    (2589, "Linen Cloth", 4, 22, HUMANOID), (2592, "Wool Cloth", 14, 35, HUMANOID),
    (4306, "Silk Cloth", 24, 45, HUMANOID), (4338, "Mageweave Cloth", 35, 55, HUMANOID),
    (14047, "Runecloth", 48, 63, HUMANOID), (14256, "Felcloth", 45, 63, DEMON),
    (21877, "Netherweave Cloth", 58, 73, HUMANOID)]
SKIP = re.compile(r"Ward\b|Totem|Captive|Portal|Structure|Spirit|Image of|Trigger|Bunny", re.I)
lines = ["-- Professions Assistant: the mobs each cloth drops from (QuestieDB has none for",
         "-- cloth): hostile humanoid and undead camps by faction, demons for Felcloth,",
         "-- in the cloth's levels. Made by tools/gen_cloth_mobs.py from QuestieDB.",
         "local _, ns = ...", "ns.ClothMobs = {"]
for item, name, lo, hi, groups in TIERS:
    ids = sorted({m[3] for f, l in fac.items() if f != "None" and int(f) in groups
                  for m in l if lo <= m[2] <= hi and not SKIP.search(m[0])})
    print(name, len(ids))
    body = ", ".join(map(str, ids))
    lines.append("\t[%d] = { -- %s, levels %d-%d" % (item, name, lo, hi))
    for i in range(0, len(ids), 16):
        lines.append("\t\t" + ", ".join(map(str, ids[i:i+16])) + ",")
    lines.append("\t},")
lines.append("}")
open(sys.argv[2], "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
