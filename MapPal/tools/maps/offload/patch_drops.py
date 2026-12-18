# patch_drops.py DungeonPaths.lua iid PD.json [minDrop]: add one-way drop legs whose biggest drop >= minDrop yd
import sys, json, math, re
P, iid, pdf = sys.argv[1], int(sys.argv[2]), sys.argv[3]; MIN = float(sys.argv[4]) if len(sys.argv) > 4 else 15
s = open(P).read()
m = re.search(r'DM\.PATHS\[%d\] = \{\n(.*?)\n\}\n' % iid, s, re.S)
lines = m.group(1).split('\n'); legs = {}
for l in lines:
    k, v = re.match(r'\t\["([^"]+)"\] = "([^"]*)",', l).groups(); legs[k] = v
def enc(pts): return ';'.join('%g,%g,%g' % tuple(p) for p in pts)
def dec(v): return [tuple(map(float, q.split(','))) for q in v.split(';')]
n = 0
for k, pts in json.load(open(pdf)).items():
    big = max([a[2] - b[2] for a, b in zip(pts, pts[1:]) if math.dist(a[:2], b[:2]) < 14] + [0])
    if big < MIN: continue
    a, b = k.split('>')
    if a.isdigit() and b.isdigit() and int(a) < int(b) and k in legs and (b + '>' + a) not in legs:
        legs[b + '>' + a] = enc(dec(legs[k])[::-1])   # keep the walk for the way back
    legs[k] = enc(pts); n += 1; print('drop leg', k, 'biggest drop %.0f' % big)
body = '\n'.join('\t["%s"] = "%s",' % (k, v) for k, v in legs.items())
s = s[:m.start(1)] + body + s[m.end(1):]
open(P, 'w', newline='\n').write(s); print('patched', n)
