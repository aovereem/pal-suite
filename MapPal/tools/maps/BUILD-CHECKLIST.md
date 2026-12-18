# Dungeon map build checklist (routes, floors, 3D)

Run these in order for every new or rebuilt dungeon. Device = PC2024, folder AddOns\_retired\mapwork.

1. **Game build.** The game patches. Use the newest CASC build config: graph.sh picks it itself
   (newest file in Data/config with a `root =` line). An old config fails with a KeyError in casc.py.
2. **Walk graph.** `graph.sh KEY` -> G_KEY.pkl. Slope limit PLAN_NZ=0.64 = the game's own walkable limit.
   (Before Dec 15 2026 it was 0.8. That cut every ~40 degree stair ramp and left whole floors unconnected:
   Scholomance's lower floor and Gandling's hall had no way in.)
3. **One piece?** `python3 comp.py 1.0 G_KEY.pkl` (edit the two test points at the top for the map):
   every floor should be in one component. A floor that is its own component = stairs missing.
   Find them with `near.py D C x y radius` (lists upward-facing triangles; stair treads show as rising z
   steps; flag 0x24 tris are render-only, the walkable collision is the 0x08 ramp under them).
4. **Paths.** `paths.py G_KEY.pkl route_stops.json sp/X.json <instanceID> P_<id>.json`.
5. **Check paths (must say flagged 0).** `python3 tools/maps/check_paths.py P_<id>.json`
   JUMP = straight up/down at one spot (missing stairs, or a real drop/lift: verify in a guide or in game).
   STEEP = steeper than any stair. Never ship a map with unexplained flags; if a drop is real, note it
   in the map's notes so the route says "jump down".
6. **Into the addon.** Copy P_<id>.json to tools/maps/paths/, splice its block into DungeonPaths.lua
   (build_paths.py on a folder with just that file; DungeonPaths.lua has hand edits, don't rebuild it whole).
7. **3D Floors (stacked maps).** `tools/maps/iso/floors3d.py` (args in its header and in project memory
   dungeon-3d), then preview offline with fdump.lua + fprev.py before installing. Check every stair
   letter sits on its staircase (crop check) and every boss lands on its floor.
8. **Tests, install, md5.** tests/run.js all passed; stage live files first, commit, compare md5s.

Status (Dec 15 2026): every route in DungeonPaths.lua checks clean (`check_paths.py ../../DungeonPaths.lua`).
Rebuilt at slope 0.64: Scholomance, BFD, BRD, BWL, ZG (Jeklik's temple top still only joins by a 10 yd
climb, so its legs stay out), Naxxramas main (Thaddius/Frostwyrm legs kept from the old build; the 4H step
patched onto the real ramp). ZG graph: PLAN_WMOS = every ADT WMO in box -12520..-11380, -2290..-1140
(placements.py on WDT 791432), PLAN_TERRAIN=791432, PLAN_BOX=-12500,-11400,-2267,-1157, cell 1.0.
All device scripts (graph.sh, rp.sh, one.sh, poi.sh) now use 0.64 and the newest build config.
Flat drawn maps (the TGAs) were rendered at 0.8 too: steep stairs may be thin or missing on them.
Redraw a map with rp.sh/poi.sh + texfloor when it looks wrong.

Dec 15 2026 (1.44.5): AQ20 + Forever routes built with plan.py in the cloud container (tools/maps/offload/README.md).
Drop shortcuts shipped: WC (Verdan), BFD (into the lake to Old Serra'kis), ZG (off Hakkar's temple into the river).
check_paths.py flags those legs STEEP on purpose (7 flags), plus 2 for the last flight up Jeklik's temple (ZG, 1.52.2: graph rebuilt in the container with PLAN_KEEPMIN=2000 so the approach to her temple is kept; the steep top stairs have no collision at 0.64). Drops come from paths_drop.py with DROP_DRY=0 (water only),
kept by offload/patch_drops.py when the biggest drop is >= 15 yd (the walk is kept as the reverse key).
Don't drop-scan graphs still built at slope 0.8: stairs they're missing show up as false drops.
