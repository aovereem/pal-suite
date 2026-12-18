Dungeon map images (MapPal/Maps/*.tga) are stitched from the game's own minimap tiles.
1. Read the dungeon's WDT (FDID from the wowdev listfile, e.g. world/maps/stratholme/stratholme.wdt = 791063);
   its MAID chunk gives each ADT tile's minimap BLP FDID (8 uint32 per tile, minimap = index 7).
2. Decode each 512x512 BLP2 with Pillow, paste at ((x - x0) * 512, (y - y0) * 512).
3. World coords: worldX(north) = (32 - tileY) * 533.333 - py * 533.333/512, worldY = (32 - tileX) * 533.333 - px * 533.333/512.
4. Crop 1024x1024 around the playable part, save as 32-bit TGA into MapPal/Maps.
   DungeonMap.lua MAPS[instanceID]: top = worldX at the crop's top edge, left = worldY at its left edge, ypp = 533.333/512.
Boss spots: CMaNGOS classic-db creature table (map = instance id) + areatrigger_teleport for entrances.
Stratholme: tiles 36-40 x 24-27, crop (650, 0)-(1674, 1024) of the 2560x2048 stitch.

1.15.0 (scripts in this folder, run on the PC with $HOME/terrain's casc.py beside them):
- crop.py D C <wdtFDID> xmin xmax ymin ymax pad 1024 <outbase> ['[["name",x,y],...]']: stitches the tiles under a
  world box (spawn range + pad), writes <outbase>.tga and a marked preview, prints top/left/ypp for DM.MAPS.
  Zul'Farrak 791169 (1261 1926 667 1305 60). Scarlet Monastery 788662, one crop per wing:
  Graveyard 1660 1900 975 1480 15, Cathedral 820 1225 1300 1480 25, Armory 1540 1990 -470 -290 20, Library 100 300 -460 -150 20;
  the flat minimap grey (109,109,109) is painted dark (22,18,14) where a 5x5 block is all grey.
- plan.py D C <wmoFDID> cx cy cz yaw cell <outbase> spawns.json: floor plan of an indoor dungeon from its WMO
  (build_indoor.py floors with head room, keeps the parts the boss spawns stand on, lighter = higher, walls outlined).
  Ragefire Chasm: WMO 109483 at 0 0 0 yaw 0 (local x,y negated), cell 0.5; 6/6 spawns on the floor, 6% cells stacked (ramps).
1.15.1: plan.py height bands: PLAN_BASE=<reference z> PLAN_STEP=12 env vars; bands centred on the reference (RFC entrance z -15.5),
bands under 1% of the floor merged, contour lines at band edges, stripes where another path runs underneath. Prints the band
colours for DM.MAPS[..].key; spots get z = for "24 yd down" labels (levels = { base, from }).
1.15.2: plan.py PLAN_MARKS=1 (default) writes band step numbers (one per patch >= 250 sq yd, at its most inside point) and white downhill arrows where the smoothed floor slope is 0.2-0.85 (PLAN_RAMP, every PLAN_ARROW=22 yd).
1.16.0: PLAN_LEVELS=3 (or 2) splits floor heights into levels at the cuts that minimise in-level spread (RFC: -39, -11), flat colours, edge lines, and prints links = where levels meet on continuous floor (|dz|<1.2, >=4 yd, 25 yd apart) for "ramp" spots.
1.16.1: a player wants each level on its own page, nothing overlapping: PLAN_PAGE=k PLAN_CUTS=-39,-11 draws only nodes in level k (same crop for all pages, other floors as a faint shadow). RFC pages Upper/Middle/Lower (start = 2), ramp spots carry to = page; clicking one turns to that floor.
1.16.2: lava/water = WMO group MLIQ (magma type 2 in RFC: 3 pools at -64.5, -30.1, -28.2); floor under a liquid surface (z < h - 0.4) is not walkable and drawn lava red on the floor its surface belongs to. PLAN_NZ=0.8 (floors up to ~37 deg) strips steep pit walls; RFC crop now top 15.742 left 301.027 ypp 0.424805.
1.16.4: overlaps within one floor (two paths of the same level >2.5 yd apart in one column) get a soft blurred darker shade (GaussianBlur 6, up to -45%), no stripes.
1.16.4 (a player chose this over floor pages): one map, gradient (lighter = higher), lava red, PLAN_UNDER=1 draws dashed edges + light shade where a path runs underneath. Run: PLAN_NZ=0.8 PLAN_UNDER=1 plan.py D C 109483 0 0 0 0 0.5 out rfc_sp.json. Floor pages kept in AddOns/_retired/rfc-floors.

## 1.17.0: every other classic dungeon (2026-12-13)
- Floors: `PLAN_AUTO=1` prints overlap for 1-4 floors. Rule: fewest floors with overlap about <= 7-10%.
  One map: Stockade, WC, BFD, Deadmines (WMOs + terrain), RFK, RFD, Uldaman, Maraudon, BRD, Dire Maul North.
  Floor pages: Scholomance 77.2,108.2; Sunken Temple -108.8,-68.8; Gnomeregan -273,-187; SFK 89.8,137.8; BRS -6.2,77.8;
  Dire Maul East -15 and West -1.5 (wings cut with `PLAN_CROP=xmin,xmax,ymin,ymax`).
- Floor pages: `rp.sh <name> <spawns> <cell> <cuts> "<pages>" <fdid cx cy cz yaw>` (PLAN_PAGE per floor). Same gradient
  and dashed-underneath style as one maps; other floors a faint shadow; JSON `plinks` = where this floor joins another
  (becomes clickable "Up to / Down to" spots).
- Liquids: WMO roots with MOHD flag 0x4 give a LiquidType id in MOGP+0x34 (BRD/BRS 7 = slow magma; 5 = slow water).
  Older roots use the MLIQ tile nibble. Lava/slime at any depth and water deeper than 1.5 yd are never floor.
- gen_dungeons.py writes the DM.MAPS entries (bosses by name from classic-db spawns, loot from DropPal Enemies.lua,
  key rows from the colours actually in each picture); review_sheet.py draws spots on every page for checking.
- Not placed (event/summoned): Mutanus, Lady Anacondra, Baron Aquanis, Tuten'kash, Plaguemaw, Ironaya, Hurley,
  Kirtonos, Gandling, the Sunken Temple troll minibosses/dragons/Avatar, Grubbis, Urok, Gizrul, Solakar, Rend.

## 1.18.0: Forever's own dungeons (2026-12-13)
- Instance ids (GetInstanceInfo): 2959 Dalaran, 2970 Drowned City, 2974 Blackmaw Hold, 2994 Alcaz Prison, 2998 Excavation Site,
  2999 Ruins of Lordaeron, 3001 Shaper's Terrace, 3039 Krol'dok, 3065 Hall of Thanes. WDT FDIDs from the community listfile
  (world/maps/<id>/<id>.wdt). Five are encrypted: casc_with_keys.py + salsa.py decrypt BLTE 'E' chunks with the public
  wowdev/TACTKeys WoW.txt (put next to casc.py as tactkeys.txt).
- Outdoor ones: crop.py from minimap tiles; flat grey "no art" tiles painted dark. Alcaz (WMO 7490002 at -8795.4,2816.3,46.2)
  and Hall of Thanes (WMO 7732775 at 0,0,500, PLAN_ZMIN=400 drops a separate shell ~470 yd below) with plan.py; no spawns ->
  keeps connected parts >= 15% of the largest.
- No boss/entrance spots: no public spawn data; Dungeon Journal's new-dungeon maps are its own drawings (no game coordinates).
