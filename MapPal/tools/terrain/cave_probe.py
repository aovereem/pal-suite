# Debug one model for build_caves.py: spawns, ground, floors, doors, reachability.
import sys, os, math, pickle, heapq
args = sys.argv[1:]
sys.argv = sys.argv[:1] + args[:7] + ['none']
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build_passages.py')).read().split("if STEP == 'scan':")[0])
P = pickle.load(open(PL, 'rb')); uid = int(args[7]); x, y, z = map(float, args[8].split(','))
v = P[uid]
CL = clusters(P); mem = [m for k, m in CL.items() if uid in m][0]; print('cluster', len(mem), cluster_box(P, mem))
r = scan_group([(P[u][0],) + tuple(P[u][1:7]) + (P[u][9],) for u in mem])
print('scan', type(r), r if isinstance(r, str) else (len(r['nodes']), len(r['doors']), len(set(r['doors'].values()))))
col, row = int((ORIGIN - y) / TCELL), int((ORIGIN - x) / TCELL)
g = ground_tile(col // 128, row // 128); print('ground z', g[1][row % 128, col % 128])
F0, W0 = model_tris(v[0]); print('tris', len(F0), len(W0))
if isinstance(r, dict):
    i, j = int((x - r['x0']) / CELL), int((y - r['y0']) / CELL)
    for di in range(-3, 4):
        print([sorted(round(zz) for zz in r['nodes'].get((i + di, j + dj), [])) for dj in range(-3, 4)])
    zs = sorted(set(round(z_) for zs in r['nodes'].values() for z_ in zs)); print('floor z range', zs[:5], zs[-5:])
    print('door z sample', sorted(set(round(r['nodes'][(k[0], k[1])][k[2]]) for k in r['doors']))[:30])
if isinstance(r, dict):
    nodes, doors = r['nodes'], r['doors']
    def comp_from(starts):
        seen = set(starts); st = list(starts)
        while st:
            i_, j_, a_ = st.pop()
            for nb, w in neigh(nodes, i_, j_, nodes[(i_, j_)][a_]):
                if nb not in seen: seen.add(nb); st.append(nb)
        return seen
    i, j = int((x - r['x0']) / CELL), int((y - r['y0']) / CELL)
    zs0 = nodes[(i, j)]; k0 = (i, j, min(range(len(zs0)), key=lambda a: abs(zs0[a] - z)))
    C = comp_from([k0])
    print('spawn component size', len(C), 'z', min(nodes[(a, b)][c] for a, b, c in C), max(nodes[(a, b)][c] for a, b, c in C), 'doors in it', sum(1 for d in doors if d in C))
    D_ = comp_from(list(doors))
    print('door-reachable', len(D_), 'min z', min(nodes[(a, b)][c] for a, b, c in D_))
    # edge of spawn component: highest cells and their neighbours' floors
    top = sorted(C, key=lambda k: -nodes[(k[0], k[1])][k[2]])[:5]
    for a, b, c in top:
        zz = nodes[(a, b)][c]
        print('top', round(r['x0'] + (a + .5) * CELL), round(r['y0'] + (b + .5) * CELL), round(zz, 1), [[round(q, 1) for q in nodes.get((a + da, b + db), [])] for da, db in DIRS8])
if isinstance(r, dict):
    A = np.array([(a, b, nodes[(a, b)][c]) for a, b, c in D_]); B = np.array([(a, b, nodes[(a, b)][c]) for a, b, c in C])
    best = None
    for p_ in A:
        d = np.abs(B[:, 0] - p_[0]) + np.abs(B[:, 1] - p_[1]); dz = np.abs(B[:, 2] - p_[2])
        sc = d * CELL + dz * 20
        k = sc.argmin()
        if best is None or sc[k] < best[0]: best = (sc[k], p_, B[k])
    _, pa, pb = best
    for q in (pa, pb):
        print('gap end', round(r['x0'] + (q[0] + .5) * CELL, 1), round(r['y0'] + (q[1] + .5) * CELL, 1), round(q[2], 1))
    i0, j0 = int(min(pa[0], pb[0])) - 2, int(min(pa[1], pb[1])) - 2
    for di in range(int(abs(pa[0] - pb[0])) + 5):
        print(' '.join('/'.join(str(round(z_)) for z_ in nodes.get((i0 + di, j0 + dj), [])) or '.' for dj in range(int(abs(pa[1] - pb[1])) + 5)))
if isinstance(r, dict):
    def box(S):
        a = np.array([(r['x0'] + (p[0] + .5) * CELL, r['y0'] + (p[1] + .5) * CELL, nodes[(p[0], p[1])][p[2]]) for p in S])
        return [round(q) for q in a.min(0)] + [round(q) for q in a.max(0)]
    print('spawn comp box', box(C)); print('door comp box', box(D_))
    Cset = {}
    for (a, b, c) in C: Cset.setdefault((a, b), []).append(nodes[(a, b)][c])
    best = []
    for (a, b, c) in D_:
        z0 = nodes[(a, b)][c]
        for da, db in DIRS8 + [(0, 0)]:
            for z1 in Cset.get((a + da, b + db), []):
                best.append((abs(z1 - z0), a, b, z0, da, db, z1))
    best.sort()
    for t in best[:8]:
        dz, a, b, z0, da, db, z1 = t
        print('touch dz %.1f at %.0f,%.0f z %.1f -> %.1f  col floors %s / %s' % (dz, r['x0'] + (a + .5) * CELL, r['y0'] + (b + .5) * CELL, z0, z1, [round(q, 1) for q in nodes[(a, b)]], [round(q, 1) for q in nodes[(a + da, b + db)]]))

if isinstance(r, dict) and NOHEAD:
    # shortest way from the spawn to any door, and which cells on it head room would block
    dist = {k0: 0}; prev = {}; h = [(0, k0)]; hit = None
    while h:
        d, k = heapq.heappop(h)
        if d > dist[k]: continue
        if k in doors: hit = k; break
        i_, j_, a_ = k
        for nb, w in neigh(nodes, i_, j_, nodes[(i_, j_)][a_]):
            if d + w < dist.get(nb, 1e18): dist[nb] = d + w; prev[nb] = k; heapq.heappush(h, (d + w, nb))
    k = hit; n = 0
    while k is not None:
        z_ = nodes[(k[0], k[1])][k[2]]; b_ = BLOCKED.get((k[0], k[1], round(z_, 1)))
        if b_ and n < 25:
            n += 1
            print('blocked', round(r['x0'] + (k[0] + .5) * CELL), round(r['y0'] + (k[1] + .5) * CELL), round(z_, 1), 'obstacle at', round(b_[0], 1), 'from other floor' if b_[1] else '', [round(q, 1) for q in nodes[(k[0], k[1])]])
        k = prev.get(k)
    print('path len', hit and round(dist[hit]))
