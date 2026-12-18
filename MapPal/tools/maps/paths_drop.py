# paths_drop.py G_<KEY>.pkl stops.json spawn.json instanceID out.json
# One-way shortcuts: the same walk graph as paths.py, plus drops off a ledge (down at most DROP_DRY yd onto floor,
# or DROP_WET yd into deep water), which you can take down but never back up. Every ordered pair of stops is
# routed with and without drops; a leg is written only where dropping saves at least 20% and 25 yd.
# Keys "a>b" may have a > b (that direction only). DungeonMap's DM.Leg prefers an exact key over a reversed one.
import sys, json, math, heapq, os
DRY = float(os.environ.get('DROP_DRY', 9)); WETMAX = float(os.environ.get('DROP_WET', 100))
src_txt = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'paths.py')).read()
head = src_txt.split('\nout = {}')[0]
outp = sys.argv[5]
sys.argv = sys.argv[:5] + ['/dev/null']
ns = {'__name__': 'pathsx'}
exec(compile(head, 'paths.py', 'exec'), ns)
G, cells, WET, cell, W, nbrs, stops, S, rdp = ns['G'], ns['cells'], ns['WET'], ns['cell'], ns['W'], ns['nbrs'], ns['stops'], ns['S'], ns['rdp']
REACH_DRY, REACH_WET = 3.0, float(os.environ.get('DROP_REACH_WET', 7))
R = max(1, int(round(REACH_WET / cell)))
DROP = {}
nd = 0
for (i, j, a), z in G.items():
    for di in range(-R, R + 1):
        for dj in range(-R, R + 1):
            hz = math.hypot(di, dj) * cell
            if not (di or dj) or hz > REACH_WET: continue
            lst = cells.get((i + di, j + dj))
            if not lst: continue
            if any(abs(z2 - z) < 2 for _, z2 in lst): continue   # floor at our height there: not a ledge
            for b, z2 in lst:
                h = z - z2
                m = (i + di, j + dj, b)
                if h >= 2 and ((h <= DRY and hz <= REACH_DRY) or (m in WET and h <= WETMAX)):
                    DROP.setdefault((i, j, a), []).append((m, math.hypot(di, dj) * cell + 3)); nd += 1
print('drop edges', nd, file=sys.stderr)
def nbrs2(n):
    yield from nbrs(n)
    yield from DROP.get(n, ())
def dij(src, nb):
    dist = {src: 0.0}; prev = {}; pq = [(0.0, src)]
    while pq:
        d, n = heapq.heappop(pq)
        if d > dist[n]: continue
        for m, c in nb(n):
            v = d + c
            if v < dist.get(m, 1e18): dist[m] = v; prev[m] = n; heapq.heappush(pq, (v, m))
    return dist, prev
out = {}
ks = [r[1] for r in stops if S[r[1]] is not None]
for k in ks:
    d1, _ = dij(S[k], nbrs)
    d2, p2 = dij(S[k], nbrs2)
    for t in ks:
        if t == k: continue
        tn = S[t]
        a, b = d1.get(tn, 1e18), d2.get(tn, 1e18)
        if b < a * 0.8 and a - b > 25:
            path = [tn]
            while path[-1] != S[k]: path.append(p2[path[-1]])
            path.reverse()
            pts = rdp([(*W(n[0], n[1]), G[n]) for n in path], 0.9)
            out['%d>%d' % (k, t)] = [[round(p[0], 1), round(p[1], 1), round(p[2], 1)] for p in pts]
            print('shortcut %d>%d: %.0f -> %.0f yd' % (k, t, a, b), file=sys.stderr)
json.dump(out, open(outp, 'w'))
print('shortcuts', len(out))
