# Debug: ground height/walkable piece and a placed WMO's floor heights at world points.
# Usage: python3 probe.py <Data> <cfg> <wdt> <inst> <places.pkl> <NavX.lua> <workdir> <uid> x,y x,y ...
import sys, os
args = sys.argv[1:]
sys.argv = sys.argv[:1] + args[:7] + ['none']
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build_passages.py')).read().split("if STEP == 'scan':")[0])
P = pickle.load(open(PL, 'rb'))
uid = int(args[7]); v = P[uid]
r = scan_one(v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[9])
for s in args[8:]:
    x, y = map(float, s.split(','))
    col, row = int((ORIGIN - y) / TCELL), int((ORIGIN - x) / TCELL)
    g = ground_tile(col // 128, row // 128)
    lab, hgt = g
    i, j = int((x - r['x0']) / CELL), int((y - r['y0']) / CELL)
    fl = []
    for di in range(-2, 3):
        for dj in range(-2, 3):
            fl += r['nodes'].get((i + di, j + dj), [])
    print(s, 'ground z %.1f piece %d' % (hgt[row % 128, col % 128], lab[row % 128, col % 128]), 'wmo floors', sorted(set(round(z) for z in fl)))
