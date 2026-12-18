# The Pals

A set of small, vanilla-looking addons for **World of Warcraft: Forever** (interface 16001). Every Pal works on its own: install only the ones you want. A few of them get extra features when another Pal is installed, and that's noted below.

Every Pal has a minimap button. **Left-click** opens it, **right-click** opens its settings, and **drag** moves it. There are no slash commands to learn. If you hide a button, get it back from **Esc > Options > AddOns**. In the game's AddOns list, all the Pals sit together under one **Pals** header.

## Install

1. Click **Code > Download ZIP** on this page (or grab a zip from Releases).
2. Open the zip. Copy the Pal folders you want (for example `CashPal`, `BagPal`) into
   `World of Warcraft\_forever_\Interface\AddOns\`.
   Copy the folders themselves, not the `pal-suite-main` folder around them.
3. Restart the game, or type `/reload` if you're already logged in.

To update, copy the new folders over the old ones. Your settings are kept: they live in the `WTF` folder, not in the addon folders.

## What's in it

| Pal | What it does |
| --- | --- |
| **BagPal** | Extras for the game's own bags: which quest each quest item is for, marks on quest items and starters, item locks against selling and disenchanting, and a free-slot count. |
| **CashPal** | On every item tooltip: vendor price, disenchant value (and into what), and the last auction house price, with the best of the three. Shares prices with guildies. Marks the cheapest items in your bags. |
| **ClassPal** | For every class: best-in-slot gear with set bonuses and per-character tuning, a fuller character sheet, an upgrade score on item tooltips, and leveling help that sends new trainer spells to NotePal. |
| **CraftPal** | Guild crafting directory: who can make an item, its materials, craft vs buy, a request board, cooldowns, and recipes nobody in the guild has. |
| **DockPal** | One minimap button that holds the other addon buttons. |
| **DropPal** | On every item tooltip: which creature or chest drops it best. Target a creature for its abilities, drops and gold per kill. |
| **FishPal** | One-key fishing on your Interact key: cast, reel in, recast. |
| **GroupPal** | Party roles and missing buffs, a pre-dungeon ready check for yourself, and advice on loot rolls. |
| **MapPal** | Your own world map pins with a route on the minimap, plus map icons for flight masters, inns, vendors, trainers and quest givers. |
| **NotePal** | Notes and an on-screen to-do list that understands crafts, items, reputation and place reminders. |
| **QuestPal** | Quests you can pick up now, which you've done, and where each quest chain leads. |
| **ResellPal** | Auction house items that sell every day and are listed under their usual price right now: buy cheap, relist for a profit. |
| **StatsPal** | Your Statistics (kills, deaths, gold...) next to any other player's. |
| **WarlockPal** | Warlock extras in one dock, each switchable: DoT tracker and kill bar, Soul Shards, pet bar, mana ticks, reminders and more. Gear and leveling help live in ClassPal. |
| **ErrorPal** (optional) | Catches Lua errors. If a Pal breaks, click the red bug on the minimap: a report opens already selected, press **Ctrl+C** and paste it into a [new issue](../../issues). |

### Better together (all optional)

- **CashPal** adds auction prices to CraftPal, DropPal (gold per kill), GroupPal (loot rolls), NotePal and ResellPal (shares its scan).
- **BagPal** item locks stop CashPal from marking locked items as junk.
- **QuestPal** adds quest givers and the turn-in trip to MapPal, and NotePal can hold its route.
- **NotePal** can hold ResellPal's sell list and ClassPal's training reminders.

## Auction house prices, and where they come from

CashPal and ResellPal need prices. They get them three ways, newest wins:

1. **Your own scan.** At the auction house, click **Scan** in CashPal's or ResellPal's menu to read every auction in one go (the game allows this once every 15 minutes). The scan makes the auction house sluggish for a few seconds, so it only runs when you ask. Turn on **Scan when the AH opens** in settings if you'd rather it ran by itself.
2. **Your guild.** Guildies running CashPal swap the prices they've seen, so you stay up to date without scanning. Hold **Shift** on an item to see where its price came from (your scan, a guildie by name, or the hourly update) and how old it is.
3. **The hourly update (optional, advanced).** A separate program on a PC can download the whole auction house every hour from Blizzard's API. It needs your own Blizzard developer keys and isn't part of this download. You don't need it: guild sharing and your own scans cover it.

**ResellPal** also needs to know how many of each item *sell* a day, which only the hourly update can count. When one guildie runs it, ResellPal sends those numbers to everyone in the guild who has ResellPal (in the background, about half an hour for a full set). Your own auction house scan supplies the live listings. Without anyone in your guild running the update, ResellPal says so in its window and shows no flips. Gear deals, Movers and price charts need the update on your own PC.

## Guild features

CashPal (prices), CraftPal (recipes, requests, cooldowns) and ResellPal (sales numbers) talk to guildies who run the same Pal, using hidden addon messages. Nothing is sent outside your guild, and each can be turned off in its settings. Outside a guild these features simply stay quiet.

## Reporting a problem

Install **ErrorPal** (the `!ErrorPal` folder; the `!` makes it load first so it catches everything). When something breaks, click the red bug on the minimap, press **Ctrl+C**, and paste the report into a [new issue](../../issues). The report lists the error, where it happened, your game build and your Pal versions. It doesn't include your character name or realm.

## For developers

- Each Pal has offline tests in `tests/` that run the addon against a mocked WoW API with [fengari](https://github.com/fengari-lua/fengari): `npm install fengari`, then `node run.js ..` inside a Pal's `tests` folder.
- `PalKit.lua` (shared menus, windows, tooltips) is identical in every Pal; the master copy is `dev/PalKit.lua`.
- `tools/` folders hold the Python scripts that build the big data files (QuestPal and MapPal from QuestieDB, DropPal from CMaNGOS loot tables, MapPal terrain from the game's own files).
- `sh dev/make-zip.sh 1.0` builds a zip with only what the game loads. GitHub's Download ZIP leaves out `tests/`, `tools/` and `dev/` the same way.

## Credits

Data licenses (the code itself is our own):
- Quest and NPC data: built from the [Questie](https://github.com/Questie/Questie) database (GPL-3.0).
- Loot chances, creature spells, herb and ore spawns: [CMaNGOS](https://github.com/cmangos) classic-db (GPL-3.0).
- Item names and zones for drops: [pfQuest](https://github.com/shagu/pfQuest) (MIT).
- Forever-only drops and casts: Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0.
