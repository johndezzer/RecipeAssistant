# Data tools

For the addon's maintainers. Players never run any of this: the data ships
with the addon.

## Updated every day, by itself

`.github/workflows/update-data.yml` runs every day on GitHub (and by hand
from the Actions tab). It fetches **forever-db** (github.com/Woulve/forever-db),
**Drop Tables** (github.com/valcheffnet/DropTables) and **What's Training?**
(github.com/fusionpit/WhatsTraining), runs the two imports below, and commits
`Data/` when anything changed.

To run them by hand, with ForeverDB's files in a folder (and, for the drop
lists to keep only mobs killed on WoW Forever, Drop Tables'
`DropTables_Data` folder):

    luajit tools/import_foreverdb.lua "<ForeverDB folder>" "<path>/ProfessionsAssistant" "<DropTables_Data folder>"

and with What's Training? and its `WhatsTraining_RecipeSources` addon in the
AddOns folder, next to ProfessionsAssistant:

    luajit tools/import_whatstraining.lua "<path>/Interface/AddOns"

Both run the other addons' files with no access to the system: data only.

## By hand, now and then

- `gen_gather_nodes.py`: which nodes give each herb and ore, from QuestieDB
  (`Data/GatherNodes.lua`).
- `gen_cloth_mobs.py` (with `cloth_factions.py`): which mobs drop each
  cloth, from QuestieDB (`Data/ClothMobs.lua`).
- `gen_fish_zones.py`: the fish of each zone, from Zone Info: Forever
  (`Data/FishZones.lua`).
