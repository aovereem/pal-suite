# paths.py G_<KEY>.pkl stops.json spawn.json instanceID out.json [from_lo from_hi]
# Walking paths between a dungeon's entrance and every boss (all pairs a<b), on plan.py's walk graph
# (PLAN_GRAPH dump: kept, dry floor nodes). Steps: 8 neighbours, height change under 1 yd (1.4 diagonal).
import sys, json, pickle, math, heapq
gp, stp, spp, iid, outp = sys.argv[1:6]
lo_ = int(sys.argv[6]) if len(sys.argv) > 6 else 0
hi_ = int(sys.argv[7]) if len(sys.argv) > 7 else 999
iid = int(iid)
g = pickle.load(open(gp, 'rb')); G = g['G']; WET = g.get('wet', set()); x0, y0, cell = g['x0'], g['y0'], g['cell']
cells = {}
for (i, j, a), z in G.items(): cells.setdefault((i, j), []).append((a, z))
spawns = {}
for nm, sx, sy, sz in json.load(open(spp)): spawns.setdefault(nm, []).append((sx, sy, sz))
stops = [r for r in json.load(open(stp)) if r[0] == iid]
def W(i, j): return x0 + (i + .5) * cell, y0 + (j + .5) * cell
def snap(r):
    _, k, nm, x, y, page, flo, fhi = r
    zs = None
    for sx, sy, sz in spawns.get(nm, []):
        if math.hypot(sx - x, sy - y) < 8: zs = sz
    ci, cj = int((x - x0) / cell), int((y - y0) / cell); R = int(float(__import__("os").environ.get("PATHS_SNAP", "10")) / cell)
    best = None
    for di in range(-R, R + 1):
        for dj in range(-R, R + 1):
            for a, z in cells.get((ci + di, cj + dj), []):
                if flo is not None and not (flo - 2 <= z <= (fhi if fhi is not None else 1e9) + 2): continue
                d = math.hypot(di * cell, dj * cell) + (abs(z - zs) if zs is not None else 0) + (5 if (ci + di, cj + dj, a) in WET else 0)
                if best is None or d < best[0]: best = (d, (ci + di, cj + dj, a))
    return best[1] if best else None
N8 = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]
def nbrs(n):
    i, j, a = n; z = G[n]
    for di, dj in N8:
        diag = di and dj
        lim = 1.4 if diag else 1.0
        for b, z2 in cells.get((i + di, j + dj), []):
            if abs(z2 - z) < lim:
                if diag and not (cells.get((i + di, j)) and cells.get((i, j + dj))): continue  # no corner cutting
                m = (i + di, j + dj, b)
                yield m, math.sqrt((cell * (1.414 if diag else 1)) ** 2 + (z2 - z) ** 2) * (3.0 if m in WET else 1.0)  # swimming: only when walking round is far
# parts of the floor the 1-yd step rule leaves apart (a steep step, a short drop, a gap a doodad bridges):
# join neighbouring big parts where the height change is under 3 yd (then 6 if a stop is still cut off)
EXTRA = {}
def label():
    lab = {}; sizes = []
    for s0 in G:
        if s0 in lab: continue
        st = [s0]; lab[s0] = len(sizes); n = 0
        while st:
            x = st.pop(); n += 1
            for m, _ in nbrs(x):
                if m not in lab: lab[m] = len(sizes); st.append(m)
        sizes.append(n)
    return lab, sizes
def bridge(lab, sizes, lim):
    added = 0
    for (i, j, a), z in G.items():
        ca = lab[(i, j, a)]
        if sizes[ca] < 200: continue
        for di, dj in N8:
            for b, z2 in cells.get((i + di, j + dj), []):
                m = (i + di, j + dj, b); cb = lab[m]
                if cb != ca and sizes[cb] >= 200 and abs(z2 - z) < lim:
                    c = (math.hypot(di * cell, dj * cell) + abs(z2 - z)) * 2
                    EXTRA.setdefault((i, j, a), []).append((m, c)); added += 1
    return added
_nb = nbrs
def nbrs(n):
    yield from _nb(n)
    yield from EXTRA.get(n, ())
def rdp(pts, eps):
    if len(pts) < 3: return pts
    a, b = pts[0], pts[-1]
    dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]; L = math.sqrt(dx * dx + dy * dy + dz * dz) or 1e-9
    best, bi = 0, 0
    for k in range(1, len(pts) - 1):
        p = pts[k]; t = max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy + (p[2] - a[2]) * dz) / L / L))
        d = math.dist(p, (a[0] + dx * t, a[1] + dy * t, a[2] + dz * t))
        if d > best: best, bi = d, k
    if best <= eps: return [a, b]
    return rdp(pts[:bi + 1], eps)[:-1] + rdp(pts[bi:], eps)
S = {r[1]: snap(r) for r in stops}
for lim in (3.0, 6.0):
    lab, sizes = label()
    cs = set(lab[S[r[1]]] for r in stops if S[r[1]] is not None)
    if len(cs) <= 1: break
    print('stops in', len(cs), 'parts; joining steps under', lim, 'yd:', bridge(lab, sizes, lim), file=sys.stderr)
else:
    for _round in range(4):  # again after each round: a part joined in one round can carry the next one
        lab, sizes = label()
        if len(set(lab[S[r[1]]] for r in stops if S[r[1]] is not None)) <= 1: break
        # still apart (the way across is a prop the map data doesn't hold, or a jump): join each cut-off part
        # to the main part at their closest point, if that's within 15 yd across and 10 yd up/down
        lab, sizes = label()
        cnt = {}
        for r in stops:
            if S[r[1]] is not None: cnt[lab[S[r[1]]]] = cnt.get(lab[S[r[1]]], 0) + 1
        main = max(cnt, key=lambda c: (cnt[c], sizes[c]))
        B = 5.0; buck = {}
        import os; GZ = float(os.environ.get('PATHS_GAPZ', 10)); GH = float(os.environ.get('PATHS_GAPH', 0)); GM = float(os.environ.get('PATHS_GAPMAX', 15)); R_ = int(GM // B) + 1  # steep ramps the floor test drops
        for n, z in G.items():
            if lab[n] == main:
                x, y = W(n[0], n[1]); buck.setdefault((int(x // B), int(y // B)), []).append((x, y, z, n))
        for c in cnt:
            if c == main: continue
            best = None
            for n, z in G.items():
                if lab[n] != c: continue
                x, y = W(n[0], n[1]); bx, by = int(x // B), int(y // B)
                for u in range(bx - R_, bx + R_ + 1):
                    for v in range(by - R_, by + R_ + 1):
                        for x2, y2, z2, m in buck.get((u, v), ()):
                            h = math.hypot(x2 - x, y2 - y)
                            if h <= GM and abs(z2 - z) <= GZ and h >= GH:
                                d = h + abs(z2 - z)
                                if best is None or d < best[0]: best = (d, n, m)
            if best:
                d, n, m = best
                EXTRA.setdefault(n, []).append((m, d * 3)); EXTRA.setdefault(m, []).append((n, d * 3))
                print('gap joined', round(d, 1), 'yd at', [round(v, 1) for v in W(n[0], n[1])], file=sys.stderr)
            else: print('part', c, 'stays cut off', file=sys.stderr)
for r in stops:
    if S[r[1]] is None: print('no floor for', r[2], file=sys.stderr)
out = {}
for r in stops:
    k = r[1]
    if not (lo_ <= k <= hi_) or S[k] is None: continue
    targets = {S[t[1]]: t[1] for t in stops if t[1] > k and S[t[1]] is not None}
    if not targets: continue
    src = S[k]; dist = {src: 0.0}; prev = {}; pq = [(0.0, src)]; left = set(targets)
    while pq and left:
        d, n = heapq.heappop(pq)
        if d > dist[n]: continue
        left.discard(n)
        for m, c in nbrs(n):
            nd = d + c
            if nd < dist.get(m, 1e18): dist[m] = nd; prev[m] = n; heapq.heappush(pq, (nd, m))
    for tn, tk in targets.items():
        if tn not in dist: print('no way', k, '->', tk, file=sys.stderr); continue
        path = [tn]
        while path[-1] != src: path.append(prev[path[-1]])
        path.reverse()
        pts = [(*W(n[0], n[1]), G[n]) for n in path]
        pts = rdp(pts, 0.9)
        out['%d>%d' % (k, tk)] = [[round(p[0], 1), round(p[1], 1), round(p[2], 1)] for p in pts]
    print('from', k, 'done', len(dist), file=sys.stderr)
json.dump(out, open(outp, 'w'))
print('paths', len(out), 'points', sum(len(v) for v in out.values()))
