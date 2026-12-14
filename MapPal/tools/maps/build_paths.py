# build_paths.py paths_dir out.lua : walking paths (from paths.py) -> DungeonPaths.lua
# Each path is a string "x,y,z;x,y,z;..." (decoded only when a route is drawn: keeps memory low)
import sys, json, glob, os, re
d, out = sys.argv[1], sys.argv[2]
L = ['-- MapPal dungeon walking paths, made by tools/maps/paths.py + build_paths.py from the game\'s floor geometry.',
     '-- PATHS[instanceID]["a>b"]: entrance (0) / boss list index a to b (a < b); "d2>b" = from the second way in (e.g. Strat Service Entrance), "x,y,z;..." in world yards.',
     'local _, ns = ...', 'local DM = ns.DungeonMap', 'DM.PATHS = DM.PATHS or {}']
tot = 0
for f in sorted(glob.glob(os.path.join(d, 'P_*.json')), key=lambda p: int(re.findall(r'\d+', os.path.basename(p))[0])):
    iid = int(re.findall(r'\d+', os.path.basename(f))[0])
    P = json.load(open(f))
    L.append('DM.PATHS[%d] = {' % iid)
    for k in sorted(P, key=lambda s: tuple((0, int(v)) if v.isdigit() else (1, 0) for v in s.split('>')) + (s,)):
        s = ';'.join('%g,%g,%g' % tuple(p) for p in P[k]); tot += len(P[k])
        L.append('\t["%s"] = "%s",' % (k, s))
    L.append('}')
open(out, 'w', newline='\n').write('\n'.join(L) + '\n')
print('points', tot, 'bytes', os.path.getsize(out))
