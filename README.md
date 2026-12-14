# Recipe Assistant

For World of Warcraft Forever.

## Install these too

- **[Questie](https://www.curseforge.com/wow/addons/questie)** and
  **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb/files/all?page=1&pageSize=20&gameVersionTypeId=88568&showAlphaFiles=hide)**
  (the top file, marked Forever): the recipes that drop and the mobs that drop them, reagent
  drops and spawns, and vendors for recipes ours knows none for.
- **[Auctionator](https://www.curseforge.com/wow/addons/auctionator)**: the
  auction prices of reagents.

Recipe Assistant still loads without them, with those parts left out. Also
used when installed: **Auction House Assistant** (the price moves of
reagents), **Quest Assistant** or **TomTom** (an arrow to the waypoint).

## What it does

The recipes you can buy, by zone and vendor:

- The minimap button: left-click opens the window, right-click the settings
  (Options > AddOns > Recipe Assistant), drag moves it. A key for the window
  can be set on that page or in Key Bindings.
- Above the table, a tile for each of your professions (your skill, how many
  recipes to learn now and later). A profession no vendor sells a recipe
  for (Herbalism, Fishing) shows only its next rank.
- The Recipes tab (first): the chosen profession's ranks still ahead
  (Journeyman, Expert, Artisan: the skill each needs, who gives it, where,
  how far), then its recipes, each once, from the lowest skill up, with
  their cost, the nearest vendor's place and distance. The cost is the price
  seen at a vendor's window (remembered for all your characters); till you
  have seen it, four times what a vendor pays for it, as the old recipes go. Each column is as wide as its
  widest text. Click a recipe: beside it, the zones
  that sell it (their levels, how far) and there the vendors: those on your
  continent first, then each other continent once with its zones under it.
  In the tables, another continent's name stands for the distance.
- With Questie installed (QuestieDB), more from its data: vendors for
  recipes ours knows none for, and in the Recipes tab a Drop part (click its
  head to fold it): the profession's recipes that drop; click one: beside,
  by continent, the zones it drops in (their levels, how far) and the mobs
  there (their levels, the drop chance where Questie has one, the nearest
  spawn). Click
  a zone or a mob: a waypoint. Without Questie these are simply not there.
- The Zones tab: a table of zones, the ones with most recipes to learn now
  first: their levels, vendors, recipes now / later / known, the distance.
  Click a column head to sort by it. Click a zone: beside it, a section per
  profession with its vendors and the recipes each sells.
- Green: learn it now; red: not yet (more skill, a level or reputation);
  grey: known. Hover a recipe for its tooltip; Shift-click links it.
- Click a vendor (in the list or its pin on the world map): the game's map
  pin there (arrows that follow it, Quest Assistant's or TomTom's, point
  the way) and the map opened on its zone.
- Pins on the world map at the vendors that sell a recipe for you.
- The Options page: all professions or only yours, hide known recipes, map
  pins, the minimap button.

## Updating the data

After forever-db updates, with ForeverDB's files in a folder:

    luajit tools/import_foreverdb.lua "<ForeverDB folder>" "<path>/RecipeAssistant"

After What's Training? updates (with What's Training? and its "Recipe
Sources" addon in the AddOns folder):

    luajit tools/import_whatstraining.lua "<path>/Interface/AddOns"

## Thanks

**Questie** and **QuestieDB** by Aero, Logon, Muehe, TheCrux (BreakBB),
Drejjmit, Dyaxler, Cheeq, TechnoHunter, Yttrium and everyone else in the
Questie team (GPL-3): drops, spawns, the extra vendors and Wowhead's drop
chances are read from QuestieDB while you play, when it is installed. Two
lists in `Data/` were made from it: which gathering nodes give each herb
and ore (`GatherNodes.lua`) and which mobs drop each cloth (`ClothMobs.lua`).
Thank you!

The drops of WoW Forever's mobs and their chances (`Data/Drops.lua`, trade
goods and recipes) are from **forever-db**, the ForeverDB addon by
**Fatedfr** (https://github.com/Woulve/forever-db), GPL v3. It merges the
Drop Tables contributors' WoW Forever loot counts (CC BY-SA 4.0), QuestieDB,
VMaNGOS, cMaNGOS, pfQuest and AllTheThings; their licences are in
`LICENSE-ForeverDB/`. Thank you all! Recipe Assistant keeps its own copy and
does not need ForeverDB installed. That file is GPL v3, as forever-db is.

The recipe and vendor database is from **What's Training?** by **Sveng**
(MIT licence, see `LICENSE-WhatsTraining.txt`). Thank you! Recipe Assistant
keeps its own copy in `Data/` and does not need What's Training? installed.

The levels of the zones Forever added (Hyjal, Zephras Isle, Riverglades,
Shen'dralas) and the fish each zone's waters give (`Data/FishZones.lua`, made
by `tools/gen_fish_zones.py`) and the skill each herb and ore needs
(`Data/NodeSkill.lua`) are from **Zone Info: Forever** by **Vaniron**.
Thank you! Recipe Assistant keeps its own copy and does not need Zone Info:
Forever installed.

**Auctionator** by **plusmouse** and **Borjamacare**: the auction prices of
reagents. Thank you!

The minimap button: **LibDataBroker-1.1** (tekkub), **LibDBIcon-1.0**
(funkehdude), **CallbackHandler-1.0** and **LibStub** (the WowAce
authors), kept in `libs/`. Thank you!
