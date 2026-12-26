# Professions Assistant

For World of Warcraft Forever.

## Install these too

- **[Questie](https://www.curseforge.com/wow/addons/questie)** and
  **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb/files/all?page=1&pageSize=20&gameVersionTypeId=88568&showAlphaFiles=hide)**
  (the top file, marked Forever): the recipes that drop and the mobs that drop them, reagent
  drops and spawns, and vendors for recipes ours knows none for.
- **[Auctionator](https://www.curseforge.com/wow/addons/auctionator)**: the
  auction prices of reagents.

Professions Assistant still loads without them, with those parts left out. Also
used when installed: **[Auction House Assistant](https://github.com/johndezzer/AuctionHouseAssistant)** (the price moves of
reagents), **[Quest Assistant](https://github.com/johndezzer/QuestAssistant)** or **[TomTom](https://www.curseforge.com/wow/addons/tomtom)** (an arrow to the waypoint).

## What it's for

Levelling a profession means hunting for recipes: some vendor in some town
sells the one you need, a mob somewhere drops another, and the trainer for
your next rank is on the other continent. Then you need the reagents, and
you need to know whether crafting is even worth it. Professions Assistant shows
all of that for your professions, nearest first, and puts a waypoint on
whatever you click.

## How it helps

### Where to buy your next recipes

**The problem:** recipe vendors are scattered across the world, each sells
a few recipes, and the game gives you no list. You find out about a recipe
long after you could have used it.

**How it's solved:** the minimap button (or a key you bind) opens a window
with a tile for each of your professions on top: your skill and how many
recipes you can learn now and later. Below, two ways to look:

- **Recipes tab.** The chosen profession's recipes from the lowest skill
  up, sold by vendors or taught by trainers, each with its cost and the
  nearest vendor's or trainer's place and distance. Click a recipe to see
  every zone that has it and who sells or teaches it there, your continent
  first. The cost is the trainer's fee, or the price you saw at a vendor
  (remembered for all your characters), an estimate until you've seen it.
- **Ranks ahead.** On top of the Recipes tab: Journeyman, Expert, Artisan,
  the skill each needs, and every trainer who gives it: where and how far,
  the nearest first, the other continent's too. No more hitting the skill cap
  and wondering where the next trainer is.
- **Zones tab.** The zones with the most recipes to learn now, first: their
  levels, vendors and trainers, and recipes now / later. Click a zone to see
  who is there and what each has for you. Handy when you're heading to a town
  anyway.
- **Colours.** Green: learn it now. Red: not yet (more skill, a level or
  reputation). Grey: you know it.

### Recipes that drop

**The problem:** some recipes are never sold, only dropped, and you don't
know by whom or where.

**How it's solved** (needs Questie): a Drop part in the Recipes tab, folded
until you click it, lists the profession's recipes that drop. Click one for
the zones it drops in and the mobs there: their levels, the drop chance, the
nearest spawn. Click a zone or a mob for a waypoint.

Some recipes come only from a quest. A Quest part, folded too, lists them:
the quest, who gives it, where, and how far. Click one for a waypoint to the
quest giver.

### Where reagents come from

**The problem:** a recipe wants an item you've never seen. Is it sold, do
you gather it, which mobs drop it?

**How it's solved** (needs Questie): the item's tooltip gets a line or two
on where it comes from. If it's sold, the nearest vendor who always has it.
If not, where it's gathered, who drops it, or the quest that gives it.
If a profession makes it: which one, the skill it needs, and its reagents, how
many of each and what one costs (the prices need Auctionator).
Hover a mob and what it drops is at the bottom of its tooltip: the
profession drops, and under them its other drops.
Hover a herb or a vein and its tooltip shows what one herb or ore brings at a
vendor and on the auction.
**Alt-click** the item for a waypoint, and dots on the map at every place
it comes from: the vendor, the herb or ore nodes, or the mobs that drop it.
Alt-click again, or Shift-click a dot, and the dots go.

### What's worth farming and crafting

**The problem:** you don't know which drops in a zone are worth farming,
or whether a craft makes gold or loses it.

**How it's solved** (needs Auctionator for prices):

- **Farm tab.** For your gathering professions: the reagents you can get
  in a zone, with their auction price, whether the price is moving (with
  Auction House Assistant), how many you have and the mobs that drop them.
- **Craft tab.** Your learned recipes (open your profession window once so
  it knows them) with what one costs to make (the
  reagents at auction price, or at the vendor's when a vendor always has
  them), what it sells for after the auction house's 5% cut, and the
  profit. The best ones first.
- **In the profession window.** Right of the reagents a table: the price of
  one and the total for all the craft takes, at the vendor's price or the
  auction's. Under it the sum, in place of Auctionator's To Craft line. A
  dash: no price known, and the sum leaves it out. Five or more
  reagents stand in one column too, the table beside them. Under the
  name of what you make: what a vendor pays for it, its auction price, and
  when Auctionator last scanned the whole auction house.
  In the list on the left, each recipe has the cost of one craft at its
  right, the same sum. The Filter menu can show instead what is left when you
  sell what you made, to a vendor or on the auction house after its 5% cut:
  green a gain, red a loss. Under each heading they go by the skill they need,
  the cheapest or most profitable first of the same skill, and the headings by
  the cheapest recipe in each. Unknown prices last.

### What still raises your skill

**The problem:** the profession window can show only the recipes that still
give skill, but not only the ones likely to.

**How it's solved:** before each recipe stand the skill it needs and the
game's skill-up arrow, all in the colour of its chance of a skill-up: orange is the best, green the worst, grey
none. The window's own Filter menu gets Orange, Yellow and Green (in place of
"Has skill up"): tick the ones you want to see. With none ticked, all are
there.

### What you will learn next

**The problem:** the profession window lists only what you know. What comes
next, what it takes and where to get it, you look up elsewhere.

**How it's solved:** the recipes you don't know yet are in the same list,
red, among the others and sorted as they are, up to the skill your rank
allows; search finds those above it too. Red in the Filter menu shows only
them. Click one: its reagents and prices as for any other. Under the reagents
of every recipe, known or not, are the nearest three places to get it: from
whom, at what price or chance, and how far. A click on a place: a waypoint
there.

### Getting there

Click a vendor, a zone or a mob anywhere in the window or on the map: the
game's own map pin goes there and the map opens on that zone. With Quest
Assistant or TomTom, an arrow points the way.

The Options page (Esc > Options > AddOns > Professions Assistant) has a card with a
picture for each setting: all professions or only yours, the world map's coin
tab, what a mob drops in its tooltip (off at first), and where a reagent's
tooltip says where to get it: the profession window, your bags and bank
(untick one and Alt shows it there).
The tick by the name turns the whole addon off and on again, with a reload of
the interface.

## Thanks

**[Questie](https://www.curseforge.com/wow/addons/questie)** and **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb)** by Aero, Logon, Muehe, TheCrux (BreakBB),
Drejjmit, Dyaxler, Cheeq, TechnoHunter, Yttrium and everyone else in the
Questie team (GPL-3): drops, spawns, the extra vendors and Wowhead's drop
chances are read from QuestieDB while you play, when it is installed. Two
lists in `Data/` were made from it: which gathering nodes give each herb
and ore (`GatherNodes.lua`) and which mobs drop each cloth (`ClothMobs.lua`).
Thank you!

The drops of WoW Forever's mobs and their chances (`Data/Drops.lua`, trade
goods and recipes) are from **[forever-db](https://github.com/Woulve/forever-db)**, the ForeverDB addon by
**Fatedfr** (https://github.com/Woulve/forever-db), GPL v3. It merges the
Drop Tables contributors' WoW Forever loot counts (CC BY-SA 4.0), QuestieDB,
VMaNGOS, cMaNGOS, pfQuest and AllTheThings; their licences are in
`LICENSE-ForeverDB/`. Thank you all! Professions Assistant keeps its own copy and
does not need ForeverDB installed. That file is GPL v3, as forever-db is.

Which mobs have been killed on WoW Forever comes from **[Drop Tables](https://github.com/valcheffnet/DropTables)**,
the counts of the Forever Drop Tables contributors (CC BY-SA 4.0): both drop
lists show only those mobs. Thank you!

The recipe and vendor database is from **[What's Training?](https://www.curseforge.com/wow/addons/whats-training)** by **Sveng**
(MIT licence, see `LICENSE-WhatsTraining.txt`). Thank you! Professions Assistant
keeps its own copy in `Data/` and does not need What's Training? installed.

The levels of the zones Forever added (Hyjal, Zephras Isle, Riverglades,
Shen'dralas) and the fish each zone's waters give (`Data/FishZones.lua`) and the skill each herb and ore needs
(`Data/NodeSkill.lua`) are from **[Zone Info: Forever](https://www.curseforge.com/wow/addons/zone-info-forever)** by **Vaniron**.
Thank you! Professions Assistant keeps its own copy and does not need Zone Info:
Forever installed.

**[Auctionator](https://www.curseforge.com/wow/addons/auctionator)** by **plusmouse** and **Borjamacare**: the auction prices of
reagents. Thank you!

The minimap button: **LibDataBroker-1.1** (tekkub), **LibDBIcon-1.0**
(funkehdude), **CallbackHandler-1.0** and **LibStub** (the WowAce
authors), kept in `libs/`. Thank you!
