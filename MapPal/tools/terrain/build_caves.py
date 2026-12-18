# Underground spots (NPCs and mobs in caves, tunnels and other below-ground models) for MapPal:
# for each spawn from the world database (creatures.tsv: id, map, x, y, z) that stands on a model's
# floor well below the terrain, the way in from the nearest door (where that floor meets walkable
# ground). Lets a route end inside a cave with one entrance, or start there.
# Usage: python3 build_caves.py <Data> <cfg> <wdt> <inst> <places.pkl> <NavX.lua> <workdir> <creatures.tsv> <step> [out.lua]
#   step "scan" (resumable, ~110 s a call), then "lua".
import sys, os, math, pickle, heapq, time
args = sys.argv[1:]
sys.argv = sys.argv[:1] + args[:7] + ['none']
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build_passages.py')).read().split("if STEP == 'scan':")[0])
CRE, CSTEP = args[7], args[8]
UNDER = 4.0      # terrain this much above the spawn = it is underground
SPOT = 12.0      # one spot per this many yards
P = pickle.load(open(PL, 'rb'))
spawns = []
for line in open(CRE):
    i, mp, x, y, z = line.split('\t')
    if int(mp) == INST: spawns.append((int(i), float(x), float(y), float(z)))

def ground_z(x, y):
    col, row = int((ORIGIN - y) / TCELL), int((ORIGIN - x) / TCELL)
    g = ground_tile(col // 128, row // 128)
    if g is None: return None
    return float(g[1][row % 128, col % 128])

if CSTEP == 'scan':
    t0 = time.time()
    bf = os.path.join(WORK, 'cv_by2.pkl')
    if os.path.exists(bf): by = pickle.load(open(bf, 'rb'))
    else:
        S = np.array([(ORIGIN - s[2], ORIGIN - s[1], s[3]) for s in spawns])
        by = {}
        for uid, v in sorted(P.items()):
            e = v[7]
            m = (S[:, 0] >= e[0] - 2) & (S[:, 0] <= e[3] + 2) & (S[:, 1] >= e[2] - 2) & (S[:, 1] <= e[5] + 2) & (S[:, 2] >= e[1] - 3) & (S[:, 2] <= e[4] + 3)
            if m.any(): by[uid] = [spawns[k] for k in np.flatnonzero(m)]
        CL = clusters(P); key_of = {u: k for k, m in CL.items() for u in m}
        byc = {}
        for u, ss in by.items(): byc.setdefault(key_of[u], []).extend(ss)
        by = byc
        pickle.dump(by, open(bf, 'wb'))
    CL = clusters(P)
    todo = sorted(by)
    for uid in todo:
        f = os.path.join(WORK, 'cv_%d.pkl' % uid)
        if os.path.exists(f): continue
        if time.time() - t0 > 110: break
        pickle.dump('busy', open(f, 'wb'))   # a cluster too slow to finish in one call is skipped next time
        under = []
        for s in by[uid]:
            gz = ground_z(s[1], s[2])
            if gz is not None and gz - s[3] >= UNDER: under.append(s)
        res = []
        b = cluster_box(P, CL[uid])
        if under and (b[2] - b[0]) * (b[3] - b[1]) <= 1200 * 1200:
            try: r = scan_group([(P[u][0],) + tuple(P[u][1:7]) + (P[u][9],) for u in CL[uid]])
            except Exception as ex: r = None
            if isinstance(r, dict):
                nodes, doors = r['nodes'], r['doors']
                dist, prev, src, h = {}, {}, {}, []
                for k, g in doors.items(): dist[k] = 0; src[k] = g; heapq.heappush(h, (0, k))
                while h:
                    d, k = heapq.heappop(h)
                    if d > dist.get(k, 1e18) or d > 2500: continue
                    i, j, a = k
                    for nb, w in neigh(nodes, i, j, nodes[(i, j)][a]):
                        if d + w < dist.get(nb, 1e18): dist[nb] = d + w; prev[nb] = k; src[nb] = src[k]; heapq.heappush(h, (d + w, nb))
                seen = set()
                for s in under:
                    key = (int(s[1] // SPOT), int(s[2] // SPOT))
                    if key in seen: continue
                    i, j = int((s[1] - r['x0']) / CELL), int((s[2] - r['y0']) / CELL)
                    best = None
                    for di in (-1, 0, 1):
                        for dj in (-1, 0, 1):
                            for a, z in enumerate(nodes.get((i + di, j + dj), [])):
                                k = (i + di, j + dj, a)
                                if k in dist and abs(z - s[3]) <= 3 and (best is None or dist[k] < dist[best]): best = k
                    if best is None or dist[best] < 15: continue
                    seen.add(key)
                    pts = []; k = best
                    while k is not None:
                        pts.append((r['x0'] + (k[0] + .5) * CELL, r['y0'] + (k[1] + .5) * CELL)); k = prev.get(k)
                    pts.reverse()   # door -> spot
                    pts = pts[::4] + [pts[-1]]
                    res.append((s[1], s[2], src[best], dist[best], pts, s[0]))
        pickle.dump(res, open(f, 'wb'))
    left = sum(1 for u in todo if not os.path.exists(os.path.join(WORK, 'cv_%d.pkl' % u)))
    print('models with spawns', len(todo), 'left', left, '%.0fs' % (time.time() - t0), file=sys.stderr)

if CSTEP == 'lua':
    OUT = args[9]
    spots = []
    for fn in sorted(os.listdir(WORK)):
        if fn.startswith('cv_') and not fn.startswith('cv_by'):
            r_ = pickle.load(open(os.path.join(WORK, fn), 'rb'))
            if isinstance(r_, list): spots += r_
            else: print('skipped (too slow)', fn, file=sys.stderr)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write("-- Generated by MapPal tools/terrain/build_caves.py from Forever's map files and the world database. Do not edit.\n")
        f.write('-- Underground spots: { x, y, a = ground node at the way in, secs, pts = { x, y, ... } from the way in to the spot }.\n')
        f.write('local _, ns = ...\nns.navCaves = ns.navCaves or {}\nns.navCaves[%d] = {\n' % INST)
        def thin(pts, tol=2.0):
            # Douglas-Peucker: drop points that sit within tol yards of the line between their neighbours
            if len(pts) < 3: return pts
            ax, ay = pts[0]; bx, by_ = pts[-1]; dx, dy = bx - ax, by_ - ay; L = math.hypot(dx, dy) or 1e-9
            far, fi = -1, 0
            for i_, (px, py) in enumerate(pts[1:-1], 1):
                dd = abs(dy * (px - ax) - dx * (py - ay)) / L if math.hypot(dx, dy) > 1e-6 else math.hypot(px - ax, py - ay)
                if dd > far: far, fi = dd, i_
            if far <= tol: return [pts[0], pts[-1]]
            return thin(pts[:fi + 1], tol)[:-1] + thin(pts[fi:], tol)
        for x, y, a, d, pts, npc in spots:
            pts = thin(pts)
            f.write('{ %.1f, %.1f, a = %d, secs = %.1f, pts = { %s } },\n' % (x, y, a, d / RUN, ', '.join('%.1f, %.1f' % p for p in pts)))
        f.write('}\n')
    print('spots', len(spots), 'wrote', OUT, os.path.getsize(OUT), file=sys.stderr)
