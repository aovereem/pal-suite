# check_paths.py P_*.json | DungeonPaths.lua ... : flag route steps that can't be walked as drawn.
#  JUMP = straight up/down (>3 yd of height over <3 yd across): the walk graph had no stairs there and paths.py
#         bridged two pieces. Usually the graph's slope limit was too strict (stairs are ~40 deg; use PLAN_NZ=0.64,
#         the game's own limit) or the stairs aren't in the collision at all (then it's a real drop/lift: check).
#  STEEP = steeper than 58 deg over 3+ yd: no stairs are that steep, so it's a drop or a bad join.
#  (Long flat straight hops are normal: paths.py thins straight runs to two points.)
# Exit code 1 if anything is flagged. Run after every paths.py build, before build_paths.py.
import sys, json, math, re, os
bad = 0
def load(f):
    if not f.endswith('.lua'): return json.load(open(f))
    P = {}  # DungeonPaths.lua: keys as "<instanceID> a>b"
    cur = None
    for line in open(f):
        m = re.match(r'DM.PATHS\[(\d+)\]', line)
        if m: cur = m[1]; continue
        m = re.match(r'\t\["([^"]+)"\] = "([^"]*)"', line)
        if m: P[cur + ' ' + m[1]] = [list(map(float, q.split(','))) for q in m[2].split(';') if q]
    return P
for f in sys.argv[1:]:
    P = load(f)
    seen = set()
    for k, pts in sorted(P.items()):
        for a, b in zip(pts, pts[1:]):
            h = math.hypot(b[0] - a[0], b[1] - a[1]); dz = b[2] - a[2]
            kind = 'JUMP' if abs(dz) > 3 and h < 3 else 'STEEP' if h >= 3 and abs(dz) > 1.6 * h else None
            if not kind: continue
            spot = (kind, round(a[0] / 5), round(a[1] / 5), round(a[2] / 3))
            if spot in seen: continue
            seen.add(spot); bad += 1
            print('%s %s %-8s %s at %.1f,%.1f,%.1f -> %.1f,%.1f,%.1f (across %.1f, height %+.1f)' % (os.path.basename(f), kind, k, '', *a, *b, h, dz))
print('flagged', bad)
sys.exit(1 if bad else 0)
