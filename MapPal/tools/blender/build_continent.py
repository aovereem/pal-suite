# MapPal walkable map from Blender ray casts, one ADT tile at a time (each with a one-chunk ring so
# neighbouring tiles agree), turned into MapPal's 33-yard chunk pieces (same text format as before).
#   step "tiles": python3 build_continent.py tiles <band.npz> <workdir> [workers]   -> workdir/t_<tx>_<ty>.pkl
#   step "lua":   python3 build_continent.py lua <workdir> <inst> <out.lua>
# Fine grid: CELL = CHUNK/32 (1.04 yd); a map cell (4.17 yd) is 4x4 fine cells; a chunk 32x32.
#   spot: surface with normal z >= NZ, HEAD yd head room, not under lava/slime (swim if water > SWIM deep)
#   two-way link: 8 neighbours, height step <= STEP x distance, no wall at knee or chest height
#   one-way drop: down to the next spot below in a neighbour column, up to FALL yd, nothing in the way
# A chunk's pieces = its spots joined by links inside the chunk; kept: up to 8, largest first, >= MIN spots.
import sys, os, time, pickle, math
import numpy as np
TILE = 1600.0 / 3; CHUNK = TILE / 16; MCELL = CHUNK / 8; CELL = CHUNK / 32; ORIGIN = 32 * TILE
NZ, HEAD, STEP, SWIM, FALL, MIN, ROOF = 0.64, 2.0, 1.0, 1.6, 12.0, 12, 60.0
DIRS = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]   # (dgx east, dgy south)

def load_band(path):
    d = np.load(path); tris, kind = [], []; liq = {}; tiles = []
    for k in d.files:
        if not k.startswith('tH_'): continue
        s = k[3:]; tx, ty = map(int, s.split('_')); tiles.append((tx, ty))
        H, M, hole = d['tH_' + s], d['tM_' + s], d['tHole_' + s]
        r, c = np.mgrid[0:128, 0:128]
        xa, xb = ORIGIN - ty * TILE - r * MCELL, ORIGIN - ty * TILE - (r + 1) * MCELL
        ya, yb = ORIGIN - tx * TILE - c * MCELL, ORIGIN - tx * TILE - (c + 1) * MCELL
        keep = ~hole & ~np.isnan(M)
        A = np.stack([xa, ya, H[:-1, :-1]], -1); B_ = np.stack([xa, yb, H[:-1, 1:]], -1)
        C_ = np.stack([xb, yb, H[1:, 1:]], -1); D_ = np.stack([xb, ya, H[1:, :-1]], -1); Mm = np.stack([(xa + xb) / 2, (ya + yb) / 2, M], -1)
        for p, q in ((A, B_), (B_, C_), (C_, D_), (D_, A)):
            t = np.stack([p[keep], q[keep], Mm[keep]], 1); tris.append(t); kind.append(np.zeros(len(t), np.int8))
        if 'tLiqH_' + s in d.files: liq[(tx, ty)] = (d['tLiqH_' + s], d['tLiqBad_' + s])
    mliq = []
    for k in d.files:
        if k.startswith('w_') or k.startswith('wi_') or k == 'p_all':
            # kinds: 0 terrain, 1 model inside (caves, tunnels, rooms), 2 prop, 3 model outside (streets, bridges)
            t = d[k].astype(np.float64); tris.append(t); kind.append(np.full(len(t), 2 if k == 'p_all' else 1 if k.startswith('wi_') else 3, np.int8))
        if k.startswith('l_'): mliq.append(d[k].astype(np.float64))
    T = np.concatenate(tris); K = np.concatenate(kind)
    ML = np.concatenate(mliq) if mliq else np.zeros((0, 4))
    core = d['core'] if 'core' in d.files else None
    return T, K, liq, ML, sorted(tiles), core

G = {}
def work(tile):
    tx, ty = tile; T, K, liq, ML = G['T'], G['K'], G['liq'], G['ML']
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    t0 = time.time()
    gx0, gy0 = tx * 16 - 1, ty * 16 - 1            # chunks gx0..gx0+17 (ring included)
    fj0, fi0 = gx0 * 32, gy0 * 32; NF = 18 * 32       # fine columns fj (east), rows fi (south)
    xmax, ymax = ORIGIN - fi0 * CELL, ORIGIN - fj0 * CELL; xmin, ymin = xmax - NF * CELL, ymax - NF * CELL
    sel = np.flatnonzero((G['TMAX'][:, 0] > xmin - 3) & (G['TMIN'][:, 0] < xmax + 3) & (G['TMAX'][:, 1] > ymin - 3) & (G['TMIN'][:, 1] < ymax + 3))
    if not len(sel): return tile, None
    S = T[sel]; V = S.reshape(-1, 3); Ks = K[sel]
    bvh = BVHTree.FromPolygons([(-v[1], v[0], v[2]) for v in V.tolist()], [(3 * a, 3 * a + 1, 3 * a + 2) for a in range(len(S))], epsilon=0.0)
    TOP = float(S[..., 2].max()) + 5
    # liquid per fine column
    LQ = np.full((NF, NF), np.nan); LB = np.zeros((NF, NF), bool)
    fi, fj = np.mgrid[0:NF, 0:NF]; x = ORIGIN - (fi0 + fi + .5) * CELL; y = ORIGIN - (fj0 + fj + .5) * CELL
    ttx, tty = ((ORIGIN - y) // TILE).astype(int), ((ORIGIN - x) // TILE).astype(int)
    for (a, b), (lh, lb) in liq.items():
        m = (ttx == a) & (tty == b)
        if m.any():
            rr = (((ORIGIN - x[m]) % TILE) / MCELL).astype(int).clip(0, 127); cc = (((ORIGIN - y[m]) % TILE) / MCELL).astype(int).clip(0, 127)
            LQ[m] = lh[rr, cc]; LB[m] = lb[rr, cc] > 0
    if len(ML):
        mm = ML[(ML[:, 0] > xmin - 3) & (ML[:, 0] < xmax + 3) & (ML[:, 1] > ymin - 3) & (ML[:, 1] < ymax + 3)]
        for lx, ly, lh, lb in mm:
            i0, i1 = int((ORIGIN - lx - 2.1) / CELL) - fi0, int((ORIGIN - lx + 2.1) / CELL) - fi0 + 1
            j0, j1 = int((ORIGIN - ly - 2.1) / CELL) - fj0, int((ORIGIN - ly + 2.1) / CELL) - fj0 + 1
            i0, j0, i1, j1 = max(i0, 0), max(j0, 0), min(i1, NF), min(j1, NF)
            if i0 >= i1 or j0 >= j1: continue
            blk = LQ[i0:i1, j0:j1]; up = np.isnan(blk) | (blk < lh); blk[up] = lh; LB[i0:i1, j0:j1][up] = lb > 0
    DOWN, UP, EPS = Vector((0, 0, -1)), Vector((0, 0, 1)), Vector((0, 0, 0.05))
    cols = {}
    for i in range(NF):
        xx = ORIGIN - (fi0 + i + .5) * CELL
        for j in range(NF):
            yy = ORIGIN - (fj0 + j + .5) * CELL; o = Vector((-yy, xx, TOP)); lst = []; lq = LQ[i, j]; lb = LB[i, j]
            while True:
                p, nrm, f_, _ = bvh.ray_cast(o, DOWN)
                if p is None: break
                if abs(nrm.z) >= NZ and bvh.ray_cast(p + EPS, UP, HEAD)[0] is None:
                    sw = 0
                    if lq == lq and lq > p.z and lq - p.z < 40:
                        if lb: o = p - EPS; continue
                        if lq - p.z > SWIM: sw = 1
                    # roof over your head (rock, ceiling; tree canopies and other props don't count) = indoors
                    q = p + Vector((0, 0, HEAD)); cov = 0; left = ROOF
                    while left > 0:
                        h_ = bvh.ray_cast(q, UP, left)
                        if h_[0] is None: break
                        if Ks[h_[2]] != 2: cov = 1; break
                        left -= (h_[0] - q).length + 0.05; q = h_[0] + EPS
                    lst.append((p.z, int(Ks[f_]), sw, cov))
                o = p - EPS
            if lst: cols[(i, j)] = lst
    # spots + links
    idx = {}; Z = []; KD = []; SW = []; IJ = []; CV = []; RF = []
    for (i, j), lst in cols.items():
        for a, (z, k, sw, cov) in enumerate(lst):
            idx[(i, j, a)] = len(Z); Z.append(z); KD.append(k); SW.append(sw); IJ.append((i, j)); RF.append(cov)
            # a building/city floor right above: ground under it may be the hidden terrain below a city
            CV.append(any(k2 in (1, 3) and 1.5 <= z2 - z <= 300 for z2, k2, _, _ in lst[:a]))
    def wall(i, j, za, i2, j2, zb):
        xa_, ya_ = ORIGIN - (fi0 + i + .5) * CELL, ORIGIN - (fj0 + j + .5) * CELL
        xb_, yb_ = ORIGIN - (fi0 + i2 + .5) * CELL, ORIGIN - (fj0 + j2 + .5) * CELL
        for h in (0.6, 1.4):
            s = Vector((-ya_, xa_, za + h)); e = Vector((-yb_, xb_, zb + h)); dv = e - s
            if bvh.ray_cast(s, dv.normalized(), dv.length)[0] is not None: return True
        return False
    E, DR = [], []
    for (i, j), lst in cols.items():
        for a, (z, k, sw, _c) in enumerate(lst):
            ia = idx[(i, j, a)]
            for di, dj in ((1, 0), (0, 1), (1, 1), (1, -1), (-1, 0), (0, -1), (-1, -1), (-1, 1)):
                nb = cols.get((i + di, j + dj))
                if not nb: continue
                lim = STEP * CELL * (1.4142 if di and dj else 1)
                fwd = di > 0 or (di == 0 and dj > 0)
                lower = None
                for b, (z2, k2, sw2, _c2) in enumerate(nb):
                    if fwd and abs(z2 - z) <= lim:
                        if not wall(i, j, z, i + di, j + dj, z2): E.append((ia, idx[(i + di, j + dj, b)]))
                    elif z - FALL <= z2 < z - lim and lower is None:
                        lower = b   # nb is top-down: the first one below is where you land
                if lower is not None and not wall(i, j, z, i + di, j + dj, z):
                    DR.append((ia, idx[(i + di, j + dj, lower)]))
    if not Z: return tile, {}
    Z = np.array(Z); KD = np.array(KD); SW = np.array(SW); IJ = np.array(IJ); CV = np.array(CV); RF = np.array(RF); E = np.array(E).reshape(-1, 2); DR = np.array(DR).reshape(-1, 2)
    gyc = (fi0 + IJ[:, 0]) // 32; gxc = (fj0 + IJ[:, 1]) // 32; ch = gyc * 1024 + gxc
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    inner = E[ch[E[:, 0]] == ch[E[:, 1]]]
    n = len(Z); Gm = coo_matrix((np.ones(len(inner)), (inner[:, 0], inner[:, 1])), shape=(n, n))
    _, comp = connected_components(Gm, directed=False)
    # pieces per chunk
    piece = np.full(n, -1); out = {}
    order = np.lexsort((comp, ch)); 
    chunks = {}
    for s in order.tolist(): chunks.setdefault(int(ch[s]), {}).setdefault(int(comp[s]), []).append(s)
    info = {}
    for c, comps in chunks.items():
        lst = []
        for cid, mem in comps.items():
            if len(mem) < MIN: continue
            mem = np.array(mem)
            if (KD[mem] == 0).mean() > 0.5 and CV[mem].mean() >= 0.9: continue   # terrain hidden under a city's floor
            fi_ = fi0 + IJ[mem, 0]; fj_ = fj0 + IJ[mem, 1]
            ci, cj = fi_.mean(), fj_.mean(); b = mem[np.argmin((fi_ - ci) ** 2 + (fj_ - cj) ** 2)]
            pos = ((fi0 + IJ[b, 0]) % 32 // 4) * 8 + (fj0 + IJ[b, 1]) % 32 // 4
            lst.append((len(mem), pos, cid, mem))
        lst.sort(key=lambda v: (-v[0], v[1]))
        lst = lst[:8]; plist = []
        for k_, (size, pos, cid, mem) in enumerate(lst):
            piece[mem] = k_
            plist.append(dict(pos=int(pos), size=int(size), z=float(Z[mem].mean()), zmin=float(Z[mem].min()), zmax=float(Z[mem].max()),
                              swim=bool(SW[mem].mean() > 0.5), indoor=bool(RF[mem].mean() >= 0.6), e=set(), d=set()))
        if plist: info[c] = plist
    def rel(ca, cb):
        dx = cb % 1024 - ca % 1024; dy = cb // 1024 - ca // 1024
        return 8 if dx == 0 and dy == 0 else DIRS.index((dx, dy)) if (dx, dy) in DIRS else None
    for arr, key in ((E, 'e'), (DR, 'd')):
        for a, b in arr.tolist():
            for s, t in ((a, b), (b, a)) if key == 'e' else ((a, b),):
                if piece[s] < 0 or piece[t] < 0: continue
                cs, ct = int(ch[s]), int(ch[t])
                if cs == ct and key == 'e': continue
                d = rel(cs, ct)
                if d is None: continue
                if key == 'd' and cs == ct and piece[s] == piece[t]: continue
                info[cs][piece[s]][key].add((d, int(piece[t])))
    core = {c: v for c, v in info.items() if tx * 16 <= c % 1024 < tx * 16 + 16 and ty * 16 <= c // 1024 < ty * 16 + 16}
    ring = {c: [(p['pos'], p['size']) for p in v] for c, v in info.items() if c not in core}
    for v in core.values():
        for p in v: p['d'] -= p['e']
    return tile, dict(core=core, ring=ring, secs=time.time() - t0, spots=n, links=len(E), drops=len(DR))

if __name__ == '__main__':
    step = sys.argv[1]
    if step == 'tiles':
        import bpy  # noqa: F401  (Blender: provides mathutils)
        from multiprocessing import Pool
        band, WORK = sys.argv[2], sys.argv[3]; NW = int(sys.argv[4]) if len(sys.argv) > 4 else 4
        rows = tuple(map(int, sys.argv[5].split(':'))) if len(sys.argv) > 5 else None   # core rows ty0:ty1 (inclusive)
        only = set(tuple(map(int, v.split('_'))) for v in sys.argv[6].split(',')) if len(sys.argv) > 6 else None
        os.makedirs(WORK, exist_ok=True); t0 = time.time()
        T, K, liq, ML, tiles, core = load_band(band)
        G.update(T=T, K=K, liq=liq, ML=ML, TMIN=T.min(1), TMAX=T.max(1))
        todo = [t for t in tiles if (rows is None or rows[0] <= t[1] <= rows[1]) and (only is None or t in only)
                and not os.path.exists(os.path.join(WORK, 't_%d_%d.pkl' % t))]
        print('band', band, 'tris', len(T), 'tiles to do', len(todo), '%.1fs' % (time.time() - t0), flush=True)
        with Pool(NW) as pool:
            for tile, res in pool.imap_unordered(work, todo):
                pickle.dump(res, open(os.path.join(WORK, 't_%d_%d.pkl' % tile), 'wb'))
                if res: print(tile, 'spots', res['spots'], 'chunks', len(res['core']), '%.1fs' % res['secs'], flush=True)
        print('band done %.0fs' % (time.time() - t0), flush=True)
    if step == 'lua':
        import glob
        WORK, INST, OUT = sys.argv[2], int(sys.argv[3]), sys.argv[4]
        nodes = {}
        for f in glob.glob(os.path.join(WORK, 't_*.pkl')):
            r = pickle.load(open(f, 'rb'))
            if r: nodes.update(r['core'])
        bad = 0
        for c, plist in nodes.items():
            for p in plist:
                for key in ('e', 'd'):
                    keep = set()
                    for d, ib in p[key]:
                        o = c if d == 8 else (c // 1024 + DIRS[d][1]) * 1024 + c % 1024 + DIRS[d][0]
                        if o in nodes and ib < len(nodes[o]): keep.add((d, ib))
                        else: bad += 1
                    p[key] = keep
        print('chunks', len(nodes), 'pieces', sum(len(v) for v in nodes.values()), 'dangling links dropped', bad, file=sys.stderr)
        # drop little islands nothing walks to (roof tops, tree tops, rock tops): joined pieces < ISLAND
        ISLAND = 5
        ids = {}; keys = []
        for c, plist in nodes.items():
            for k in range(len(plist)): ids[(c, k)] = len(keys); keys.append((c, k))
        par = list(range(len(keys)))
        def find(a):
            while par[a] != a: par[a] = par[par[a]]; a = par[a]
            return a
        for c, plist in nodes.items():
            for k, p in enumerate(plist):
                for d, ib in p['e'] | p['d']:
                    o = c if d == 8 else (c // 1024 + DIRS[d][1]) * 1024 + c % 1024 + DIRS[d][0]
                    ra, rb = find(ids[(c, k)]), find(ids[(o, ib)])
                    if ra != rb: par[ra] = rb
        from collections import Counter
        size = Counter(find(a) for a in range(len(keys)))
        remap = {}
        for c, plist in nodes.items():
            keep = [k for k in range(len(plist)) if size[find(ids[(c, k)])] >= ISLAND]
            for nk, k in enumerate(keep): remap[(c, k)] = nk
        gone = len(keys) - len(remap)
        new = {}
        for c, plist in nodes.items():
            nl = []
            for k, p in enumerate(plist):
                if (c, k) not in remap: continue
                for key in ('e', 'd'):
                    q = set()
                    for d, ib in p[key]:
                        o = c if d == 8 else (c // 1024 + DIRS[d][1]) * 1024 + c % 1024 + DIRS[d][0]
                        if (o, ib) in remap: q.add((d, remap[(o, ib)]))
                    p[key] = q
                nl.append(p)
            if nl: new[c] = nl
        nodes = new
        print('islands dropped', gone, 'pieces left', sum(len(v) for v in nodes.values()), file=sys.stderr)
        # lifts: (instance, name, x, y, z top, z bottom, seconds); car spots from the world database (as build_nav.py)
        LIFTS = [(1, 'Thunder Bluff lift', -1286.24, 189.72, 130.08, 68.59, 40), (1, 'Thunder Bluff lift', -1037.27, -49.24, 140.50, 69.02, 40),
                 (1, 'Great Lift', -4665.43, -1827.67, 85.41, -44.14, 50), (1, 'Freewind Post lift', -5399.19, -2504.62, 89.02, -40.53, 50)]
        def near(wx, wy, lo, hi, radius=60):
            gx, gy = int((ORIGIN - wy) // CHUNK), int((ORIGIN - wx) // CHUNK); best = None
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    c = (gy + dy) * 1024 + gx + dx
                    for k, p in enumerate(nodes.get(c, [])):
                        r_, cc = divmod(p['pos'], 8)
                        x = ORIGIN - ((gy + dy) * 8 + r_ + .5) * MCELL; y = ORIGIN - ((gx + dx) * 8 + cc + .5) * MCELL
                        dist = math.hypot(x - wx, y - wy)
                        if lo <= p['z'] <= hi and dist <= radius and (best is None or dist < best[0]): best = (dist, c * 8 + k)
            return best
        links = []
        for inst, name, x, y, zt, zb, secs in LIFTS:
            if inst != INST: continue
            mid = (zt + zb) / 2; a, b = near(x, y, mid + 10, zt + 15), near(x, y, zb - 15, mid - 10)
            print('lift', name, a, b, file=sys.stderr)
            if a and b: links.append((a[1], b[1], secs, name))
        A = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+/'
        tiles = sorted(set((c % 1024 // 16, c // 1024 // 16) for c in nodes)); out = {}
        for tx, ty in tiles:
            s = []
            for cy in range(16):
                for cx in range(16):
                    c = (ty * 16 + cy) * 1024 + tx * 16 + cx; info = nodes.get(c, [])
                    s.append(A[len(info)])
                    for p in info:
                        es = sorted(p['e']); dr = sorted(p['d'])[:20]
                        s.append(A[p['pos']]); s.append(A[(1 if p['swim'] else 0) + (2 if dr else 0) + (4 if p['indoor'] else 0)]); s.append(A[len(es)])
                        for d, ib in es: s.append(A[d * 8 + ib])
                        if dr:
                            s.append(A[len(dr)])
                            for d, ib in dr: s.append(A[d]); s.append(A[ib])
            out[ty * 64 + tx] = ''.join(s)
        with open(OUT, 'w', encoding='ascii', newline='\n') as f:
            f.write('-- Generated by MapPal tools/blender/build_continent.py (Blender ray casts of Forever\'s terrain, caves, buildings and props). Do not edit.\n')
            f.write('-- Walkable route network, instance %d: per map tile (row*64+col), 256 chunks of 6-bit text. Flags: 1 swim, 2 drops, 4 indoors.\n' % INST)
            f.write('local _, ns = ...\nns.nav = ns.nav or {}\nns.nav[%d] = {\n' % INST)
            for k in sorted(out): f.write('[%d]="%s",\n' % (k, out[k]))
            f.write('}\nns.navLinks = ns.navLinks or {}\nns.navLinks[%d] = {\n' % INST)
            for a, b, secs, name in links: f.write('{ a = %d, b = %d, secs = %d, name = "%s" },\n' % (a, b, secs, name))
            f.write('}\n')
        print('wrote', OUT, os.path.getsize(OUT), 'bytes', file=sys.stderr)
