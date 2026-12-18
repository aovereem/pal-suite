import struct
# plan.py D C fdid cx cy cz yaw cell outbase spawns.json  -> top-down floor plan of a WMO dungeon
import sys, os, json, math
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build_indoor.py')).read()
src = src.split('# Lifts (from')[0].replace('CELL = 1.5;', 'CELL = float(os.environ.get("PLAN_CELL", "1.5"));').replace('FLOOR_NZ = 0.64', 'FLOOR_NZ = float(os.environ.get("PLAN_NZ", "0.64"))')
args = sys.argv
outbase, spf = args[9], args[10]
sys.argv = args[:8] + ['x.lua', 'X', '0']
os.environ['PLAN_CELL'] = args[8]
# several buildings: PLAN_WMOS='[[fdid,cx,cy,cz,yaw],...]' (else the one on the command line)
src = src.replace('''n, gf = wmo.root_groups(c, FD)
th = math.radians(YAW + 180); ct, st = math.cos(th), math.sin(th)
F, W = [], []   # floor tris, other tris: arrays of 3 world points
for f in gf:
    v, t = wmo.group_tris(c, f)''', '''from adt import chunks as _chunks0\nLIQID = set()\nPL = json.loads(os.environ.get('PLAN_WMOS', 'null') or 'null') or [[FD, CX, CY, CZ, YAW]]
PLACE = []
for fd_, cx_, cy_, cz_, yaw_ in PL:
    n_, gf_ = wmo.root_groups(c, int(fd_)); th_ = math.radians(yaw_ + 180)
    _r = c.read_fdid(int(fd_))
    for _t, _p, _s in _chunks0(_r):
        if _t == 'MOHD' and struct.unpack_from('<H', _r, _p + 60)[0] & 4: LIQID.update(gf_)   # groupLiquid is a LiquidType id
    PLACE.append((gf_, cx_, cy_, cz_, math.cos(th_), math.sin(th_)))
F, W = [], []   # floor tris, other tris: arrays of 3 world points
for f, CX, CY, CZ, ct, st in [(g_, a_, b_, c2_, d_, e_) for gf_, a_, b_, c2_, d_, e_ in PLACE for g_ in gf_]:
    v, t = wmo.group_tris(c, f)''')
src = src.replace('F = np.concatenate(F); W = np.concatenate(W)', '''TLIQ = []
if os.environ.get('PLAN_TERRAIN'):
    import terrain_tris
    BOX = [float(v) for v in os.environ['PLAN_BOX'].split(',')]
    TT, TLIQ = terrain_tris.terrain(c, int(os.environ['PLAN_TERRAIN']), BOX)
    if len(TT):
        nrm = np.cross(TT[:, 1] - TT[:, 0], TT[:, 2] - TT[:, 0]); l = np.linalg.norm(nrm, axis=1); nz = np.where(l > 0, np.abs(nrm[:, 2]) / np.maximum(l, 1e-9), 0)
        F.append(TT[nz >= FLOOR_NZ]); W.append(TT[nz < FLOOR_NZ])
    print('terrain tris', len(TT), 'liquid cells', len(TLIQ), file=sys.stderr)
F = np.concatenate(F); W = np.concatenate(W)
if os.environ.get('PLAN_CROP'):
    CR = [float(v) for v in os.environ['PLAN_CROP'].split(',')]
    def _in(T):
        m = T.mean(axis=1); return T[(m[:, 0] >= CR[0]) & (m[:, 0] <= CR[1]) & (m[:, 1] >= CR[2]) & (m[:, 1] <= CR[3])]
    F = _in(F); W = _in(W)
if os.environ.get('PLAN_ZMIN'):
    ZM = float(os.environ['PLAN_ZMIN']); F = F[F[:, :, 2].mean(axis=1) >= ZM]; W = W[W[:, :, 2].max(axis=1) >= ZM - 5]''')
exec(compile(src, 'build_indoor', 'exec'))
import numpy as np
from PIL import Image, ImageFilter
spawns = json.load(open(spf))
keep = set(); hits = 0
for nm, sx, sy, sz in spawns:
    ci, cj = int((sx - x0) / CELL), int((sy - y0) / CELL); best = None
    for di in range(-4, 5):
        for dj in range(-4, 5):
            for a_, z in enumerate(nodes.get((ci + di, cj + dj), [])):
                d = math.hypot(di * CELL, dj * CELL, z - sz)
                if d < 6 and (best is None or d < best[0]): best = (d, (ci + di, cj + dj, a_))
    if best: keep.add(comp[best[1]]); hits += 1
    else: print('no floor near', nm, sx, sy, sz, file=sys.stderr)
if not spawns:   # no spawn data (new content): keep the big connected parts
    big_ = max(sizes); keep = set(k for k, v in enumerate(sizes) if v >= 0.15 * big_)
if os.environ.get('PLAN_KEEPMIN'): keep |= set(k for k, v in enumerate(sizes) if v >= int(os.environ['PLAN_KEEPMIN']))
print('spawns on floor', hits, '/', len(spawns), 'parts kept', len(keep), [sizes[k] for k in keep], file=sys.stderr)
Z = np.full((NX, NY), np.nan); L = np.zeros((NX, NY), int)
for (i, j, a), cid in comp.items():
    if cid in keep:
        z = nodes[(i, j)][a]
        if np.isnan(Z[i, j]) or z > Z[i, j]: Z[i, j] = z
        L[i, j] += 1
print('stacked cells', int((L > 1).sum()), 'of', int((L > 0).sum()), file=sys.stderr)
PAGE = os.environ.get('PLAN_PAGE')
from adt import chunks as _chunks
LQ = np.full((NX, NY), np.nan); LT = np.zeros((NX, NY), int)
U_ = 533.3333 / 128; UNIT_ = U_
for f_, CX, CY, CZ, ct, st in [(g_, a_, b_, c2_, d_, e_) for gf_, a_, b_, c2_, d_, e_ in PLACE for g_ in gf_]:
    g_ = c.read_fdid(f_)
    for tag, p, sz in _chunks(g_):
        if tag != 'MOGP': continue
        body = g_[p + 0x44:p + sz]
        for t2, q, s2 in _chunks(body):
            if t2 != 'MLIQ': continue
            xv, yv, xt, yt = struct.unpack_from('<4i', body, q); lcx, lcy, lcz = struct.unpack_from('<3f', body, q + 16)
            gl_ = struct.unpack_from('<I', g_, p + 0x34)[0]
            # LiquidType id -> the old nibble: 0 water, 2 magma, 3 slime (1-12 cycle water/ocean/magma/slime; 15/19 lava; 20/21 slime)
            kind_ = None
            if f_ in LIQID:
                kind_ = 2 if gl_ in (15, 19) or (1 <= gl_ <= 12 and (gl_ - 1) % 4 == 2) else 3 if gl_ in (20, 21) or (1 <= gl_ <= 12 and (gl_ - 1) % 4 == 3) else 0
            hs = struct.unpack_from('<' + 'f' * (2 * xv * yv), body, q + 30)[1::2]
            tl = body[q + 30 + 8 * xv * yv: q + 30 + 8 * xv * yv + xt * yt]
            for ty in range(yt):
                for tx in range(xt):
                    if (tl[ty * xt + tx] & 0x0F) == 0x0F: continue
                    h = max(hs[ty * xv + tx], hs[ty * xv + tx + 1], hs[(ty + 1) * xv + tx], hs[(ty + 1) * xv + tx + 1])
                    for a_ in np.arange(0.25, 1, 0.25):
                        for b_ in np.arange(0.25, 1, 0.25):
                            lx, ly = lcx + (tx + a_) * U_, lcy + (ty + b_) * U_
                            wx_ = CX + lx * ct - ly * st; wy_ = CY + lx * st + ly * ct
                            i_, j_ = int((wx_ - x0) / CELL), int((wy_ - y0) / CELL)
                            for di in range(-3, 4):
                                for dj in range(-3, 4):
                                    if 0 <= i_ + di < NX and 0 <= j_ + dj < NY:
                                        LQ[i_ + di, j_ + dj] = max(np.nan_to_num(LQ[i_ + di, j_ + dj], nan=-1e9), CZ + h)
                                        LT[i_ + di, j_ + dj] = (tl[ty * xt + tx] & 0x0F) if kind_ is None else kind_
for lx, ly, lh, kind in TLIQ:
    i_, j_ = int((lx - x0) / CELL), int((ly - y0) / CELL); r_ = int(UNIT_ / 2 / CELL) + 1
    for di in range(-r_, r_ + 1):
        for dj in range(-r_, r_ + 1):
            if 0 <= i_ + di < NX and 0 <= j_ + dj < NY and not (LQ[i_ + di, j_ + dj] >= lh):
                LQ[i_ + di, j_ + dj] = lh; LT[i_ + di, j_ + dj] = kind
print('liquid cells', int((~np.isnan(LQ)).sum()), file=sys.stderr)
def submerged(i, j, z):
    h = LQ[i, j]
    if h != h: return False
    t = LT[i, j]
    hot = t in (2, 3, 6, 7)          # magma, slime: any depth
    return z < h - (0.4 if hot else 1.5)   # water: wading is fine, swimming is not walking
SUB = np.zeros((NX, NY), bool)
for (i, j, a), cid in comp.items():
    if submerged(i, j, nodes[(i, j)][a]): SUB[i, j] = True
LQ[~SUB] = np.nan   # lava only where something lies under it
if os.environ.get('PLAN_GRAPH'):
    # walk graph for route paths: kept, dry nodes only
    import pickle
    G_ = {}; WET_ = set()
    for (i, j, a), cid in comp.items():
        if cid in keep:
            z = nodes[(i, j)][a]
            if not submerged(i, j, z): G_[(i, j, a)] = z
            elif LT[i, j] not in (2, 3, 6, 7): G_[(i, j, a)] = z; WET_.add((i, j, a))   # deep water: a swim, never lava/slime
    pickle.dump({'G': G_, 'wet': WET_, 'x0': x0, 'y0': y0, 'cell': CELL}, open(os.environ['PLAN_GRAPH'], 'wb'))
    print('graph nodes', len(G_), file=sys.stderr); sys.exit(0)
Z = np.full((NX, NY), np.nan); ZL = np.full((NX, NY), np.nan)
for (i, j, a), cid in comp.items():
    if cid in keep:
        z = nodes[(i, j)][a]
        if not submerged(i, j, z):
            if np.isnan(Z[i, j]) or z > Z[i, j]: Z[i, j] = z
            if np.isnan(ZL[i, j]) or z < ZL[i, j]: ZL[i, j] = z
Zall = Z.copy()
if os.environ.get('PLAN_AUTO'):
    # how many floors: cut heights so few cells hold two paths of the same floor
    cells = {}
    for (i, j, a), cid in comp.items():
        if cid in keep:
            z = nodes[(i, j)][a]
            if not submerged(i, j, z): cells.setdefault(i * NY + j, []).append(z)
    multi = [sorted(v) for v in cells.values() if len(v) > 1 and max(v) - min(v) > 2.5]
    tot = len(cells)
    PA, PB, PC = [], [], []
    for ci_, v in enumerate(multi):
        for k in range(len(v) - 1):
            if v[k + 1] - v[k] > 2.5: PA.append(v[k]); PB.append(v[k + 1]); PC.append(ci_)
    PA, PB, PC = np.array(PA), np.array(PB), np.array(PC, int)
    def over(cuts):
        if not len(PA): return 0.0
        same = np.digitize(PA, cuts) == np.digitize(PB, cuts)
        return len(np.unique(PC[same])) / tot
    zs = np.array([z for v in cells.values() for z in v])
    lo_, hi_ = np.percentile(zs, 1), np.percentile(zs, 99)
    cand = list(np.arange(lo_ + 3, hi_ - 3, 2.0))
    res = {0: ([], over([]))}
    best = []
    for nlev in (1, 2, 3):
        bc = None
        for t in cand:
            if any(abs(t - b) < 6 for b in best): continue
            cs = sorted(best + [t]); o = over(cs)
            if bc is None or o < bc[1]: bc = (cs, o)
        if not bc: break
        # refine: nudge each cut
        cs = bc[0]
        for _ in range(2):
            for q in range(len(cs)):
                for dt in (-3, -2, -1, 1, 2, 3):
                    tc = sorted(cs[:q] + [cs[q] + dt] + cs[q + 1:]); o = over(tc)
                    if o < bc[1]: bc = (tc, o); cs = tc
        best = list(bc[0]); res[nlev] = (best, bc[1])
    # also: how much floor area each level would get
    for k_, (cs, o) in res.items():
        share = np.bincount(np.digitize(zs, cs), minlength=len(cs) + 1) / len(zs)
        print('AUTO floors', k_ + 1, 'cuts', [round(float(x), 1) for x in cs], 'overlap %.3f' % o, 'shares', [round(float(x), 2) for x in share])
    sys.exit(0)
LQf = LQ[::-1, ::-1]
if PAGE is not None:
    PAGE = int(PAGE); PCUTS = [float(v) for v in os.environ['PLAN_CUTS'].split(',')]
    Z = np.full((NX, NY), np.nan); ZL = np.full((NX, NY), np.nan)
    for (i, j, a), cid in comp.items():
        if cid in keep:
            z = nodes[(i, j)][a]
            if int(np.digitize(z, PCUTS)) == PAGE and not submerged(i, j, z):
                if np.isnan(Z[i, j]) or z > Z[i, j]: Z[i, j] = z
                if np.isnan(ZL[i, j]) or z < ZL[i, j]: ZL[i, j] = z
    # where this floor joins another one: stairs/ramps (walkable neighbour cells on another floor)
    PL_ = []
    for (i, j, a), cid in comp.items():
        if cid not in keep: continue
        z = nodes[(i, j)][a]
        if int(np.digitize(z, PCUTS)) != PAGE: continue
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            for b, z2 in enumerate(nodes.get((i + di, j + dj), [])):
                if abs(z2 - z) < 1.0 and comp.get((i + di, j + dj, b)) in keep:
                    k2 = int(np.digitize(z2, PCUTS))
                    if k2 != PAGE: PL_.append((x0 + (i + .5) * CELL, y0 + (j + .5) * CELL, z, k2))
    PLINKS = []
    for x_, y_, z_, k_ in PL_:
        for g in PLINKS:
            if g['to'] == k_ and math.hypot(g['x'] - x_, g['y'] - y_) < 20: g['n'] += 1; break
        else: PLINKS.append({'x': round(x_, 1), 'y': round(y_, 1), 'z': round(z_, 1), 'to': k_, 'n': 1})
    PLINKS = [g for g in PLINKS if g['n'] * CELL >= 3]
if os.environ.get('PLAN_ZDUMP'):
    np.savez(outbase + '_Z.npz', Z=Z, x0=x0, y0=y0, cell=CELL)
# image: top = north (max x), left = west (max y)
Z = Z[::-1, ::-1]
m = ~np.isnan(Z)
if PAGE is not None and os.environ.get('PLAN_CLEAN', '1') == '1':
    # specks: tiny bits of this floor (props, ledges) drop out; tiny holes (under crates, pillars) fill in
    from scipy_free import label_
    lab, cnt = label_(m); mina = float(os.environ.get('PLAN_SPECK', '40')) / (CELL * CELL)
    small = np.isin(lab, [k for k, n in cnt.items() if n < mina]); Z[small] = np.nan
    hl, hc = label_(np.isnan(Z)); edge_ = set(hl[0, :]) | set(hl[-1, :]) | set(hl[:, 0]) | set(hl[:, -1])
    holes = np.isin(hl, [k for k, n in hc.items() if n < mina and k not in edge_])
    for _ in range(30):
        if not (holes & np.isnan(Z)).any(): break
        P_ = np.pad(Z, 1, constant_values=np.nan)
        nb = np.stack([P_[:-2, 1:-1], P_[2:, 1:-1], P_[1:-1, :-2], P_[1:-1, 2:]])
        with np.errstate(all='ignore'): fill = np.nanmean(nb, 0)
        sel = holes & np.isnan(Z) & ~np.isnan(fill); Z[sel] = fill[sel]
    cl_ = np.array(Image.fromarray((m * 255).astype('uint8')).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))) > 0
    holes2 = cl_ & np.isnan(Z)
    for _ in range(6):
        if not (holes2 & np.isnan(Z)).any(): break
        P_ = np.pad(Z, 1, constant_values=np.nan)
        nb = np.stack([P_[:-2, 1:-1], P_[2:, 1:-1], P_[1:-1, :-2], P_[1:-1, 2:]])
        with np.errstate(all='ignore'): fill = np.nanmean(nb, 0)
        sel = holes2 & np.isnan(Z) & ~np.isnan(fill); Z[sel] = fill[sel]
    print('specks dropped', int(small.sum()), 'holes filled', int(holes.sum()), file=sys.stderr)
    m = ~np.isnan(Z)
mAll = ~np.isnan(Zall[::-1, ::-1])
if not m.any(): m[0, 0] = True; Z[0, 0] = 0
zf = np.where(m, Z, np.nanmin(Z))
lo, hi = np.nanpercentile(Z, 2), np.nanpercentile(Z, 98)
BASE = float(os.environ.get('PLAN_BASE', 'nan')); STEPZ = float(os.environ.get('PLAN_STEP', '12'))
gy, gx = np.gradient(zf)
shade = np.clip(1 - 0.05 * (gx + gy), 0.8, 1.15)
bands = []; links = []; cuts = []
NLV = 0 if PAGE is not None else int(os.environ.get('PLAN_LEVELS', '0'))
if NLV:
    zv = np.sort(Z[m]); zv = zv[::max(1, len(zv) // 20000)]
    cands = np.arange(np.floor(zv[0]) + 2, np.ceil(zv[-1]) - 1, 1.0)
    def cost(ts):
        e = np.concatenate([[-1e9], ts, [1e9]]); c = 0
        for k in range(len(e) - 1):
            seg = zv[(zv >= e[k]) & (zv < e[k + 1])]
            if len(seg) < 0.05 * len(zv): return 1e18
            c += ((seg - seg.mean()) ** 2).sum()
        return c
    best = None
    if NLV == 2:
        for t1 in cands:
            c = cost([t1]); best = (c, [t1]) if best is None or c < best[0] else best
    else:
        for t1 in cands[::2]:
            for t2 in cands[::2]:
                if t2 <= t1 + 4: continue
                c = cost([t1, t2]); best = (c, [t1, t2]) if best is None or c < best[0] else best
    cuts = [float(t) for t in best[1]]
    LV = np.digitize(zf, cuts)            # 0 = lowest
    COLS = {2: [(150, 84, 60), (226, 196, 140)], 3: [(140, 70, 54), (200, 146, 84), (236, 214, 160)]}[NLV]
    rgb = np.zeros(Z.shape + (3,))
    for k in range(NLV): rgb[LV == k] = COLS[k]
    rgb = rgb * shade[..., None]
    edge = np.zeros_like(m)
    edge[1:, :] |= (LV[1:, :] != LV[:-1, :]) & m[1:, :] & m[:-1, :]
    edge[:, 1:] |= (LV[:, 1:] != LV[:, :-1]) & m[:, 1:] & m[:, :-1]
    rgb[edge] = rgb[edge] * 0.5
    Ls = (L[::-1, ::-1] > 1); ii, jj = np.indices(Z.shape)
    hatch = Ls & (((ii + jj) % 6) < 2); rgb[hatch] = rgb[hatch] * 0.65
    # where levels meet on continuous floor (no jump) = ramps: group those cells, one link per group
    walk = np.zeros_like(m)
    dzv = np.abs(zf[1:, :] - zf[:-1, :]); dzh = np.abs(zf[:, 1:] - zf[:, :-1])
    walk[1:, :] |= (LV[1:, :] != LV[:-1, :]) & m[1:, :] & m[:-1, :] & (dzv < 1.2)
    walk[:, 1:] |= (LV[:, 1:] != LV[:, :-1]) & m[:, 1:] & m[:, :-1] & (dzh < 1.2)
    edge = walk
    seen = np.zeros(m.shape, bool); H_, W2 = m.shape
    for r_, c_ in zip(*np.nonzero(edge)):
        if seen[r_, c_]: continue
        st = [(r_, c_)]; seen[r_, c_] = True; pts = []
        while st:
            y, x = st.pop(); pts.append((y, x))
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < H_ and 0 <= xx < W2 and edge[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True; st.append((yy, xx))
        if len(pts) * CELL < 4: continue   # under 4 yd of meeting line: noise
        pa = np.array(pts); y, x = pa[len(pa) // 2]
        ks = set()
        for yy, xx in pts[::3]:
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= yy + dy < H_ and 0 <= xx + dx < W2 and m[yy + dy, xx + dx]: ks.add(int(LV[yy + dy, xx + dx]))
        i_, j_ = NX - 1 - y, NY - 1 - x
        links.append({'x': round(x0 + (i_ + .5) * CELL, 1), 'y': round(y0 + (j_ + .5) * CELL, 1), 'z': round(float(Z[y, x]), 1), 'lv': sorted(ks), 'len': round(len(pts) * CELL, 1)})
    links.sort(key=lambda l: -l['len']); kept = []
    for l in links:
        if all(math.hypot(l['x'] - k_['x'], l['y'] - k_['y']) > 25 for k_ in kept): kept.append(l)
    links = kept
    for k in range(NLV):
        bands.append({'level': k, 'rgb': list(COLS[k]), 'lo': cuts[k - 1] if k else None, 'hi': cuts[k] if k < NLV - 1 else None, 'cells': int(((LV == k) & m).sum())})
    BASE = float('nan')
elif BASE == BASE:
    B = np.floor((zf - BASE + STEPZ / 2) / STEPZ).astype(int)
    tot = m.sum(); ks = [k for k in range(int(B[m].min()), int(B[m].max()) + 1) if (B[m] == k).sum() >= 0.01 * tot]
    bl, bh = min(ks), max(ks); B = np.clip(B, bl, bh)
    P7 = np.array([(242, 224, 168), (226, 192, 118), (206, 156, 86), (184, 120, 66), (160, 88, 56), (138, 66, 52), (118, 50, 48)], float)
    PAL = [tuple(P7[round(i * 6 / max(1, bh - bl))]) if bh - bl > 6 else tuple(P7[i]) for i in range(bh - bl + 1)]
    rgb = np.zeros(Z.shape + (3,))
    for k in range(bh, bl - 1, -1):
        col = np.array(PAL[min(len(PAL) - 1, bh - k)], float)
        sel = B == k
        rgb[sel] = col
        if sel[m].any(): bands.append({'band': k, 'rgb': [int(v) for v in col], 'lo': (-999 if k == bl else BASE + (k - .5) * STEPZ), 'hi': (999 if k == bh else BASE + (k + .5) * STEPZ), 'cells': int((sel & m).sum())})
    rgb = rgb * shade[..., None]
    edge = np.zeros_like(m)
    edge[1:, :] |= (B[1:, :] != B[:-1, :]) & m[1:, :] & m[:-1, :]
    edge[:, 1:] |= (B[:, 1:] != B[:, :-1]) & m[:, 1:] & m[:, :-1]
    rgb[edge] = rgb[edge] * 0.45
    # a path runs underneath: hatch
    Ls = (L[::-1, ::-1] > 1)
    ii, jj = np.indices(Z.shape)
    hatch = Ls & (((ii + jj) % 6) < 2)
    rgb[hatch] = rgb[hatch] * 0.6
if not NLV and BASE != BASE:
    t = np.clip((zf - lo) / max(1, hi - lo), 0, 1)
    lowc, highc = np.array([120, 84, 48]), np.array([226, 196, 140])
    rgb = (lowc[None, None] * (1 - t[..., None]) + highc[None, None] * t[..., None]) * shade[..., None]
img = np.zeros((NX, NY, 3)); img[:] = (22, 18, 14)
# walls: ring of 2 cells around floor
mi = Image.fromarray((m * 255).astype('uint8'))
ring = np.array(mi.filter(ImageFilter.MaxFilter(5))) > 0
ringAll = np.array(Image.fromarray((mAll * 255).astype('uint8')).filter(ImageFilter.MaxFilter(5))) > 0
if PAGE is not None: img[mAll & ~m] = (40, 33, 26)   # the other floors: a faint shadow for bearings
lava = ~np.isnan(LQf) & ~m
near = np.array(Image.fromarray((m * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(max(2, int(8 / CELL))))) > 6
lava &= near   # liquid only near the walkable ground, so open sea doesn't end in a straight cut
if PAGE is not None: lava &= (np.digitize(np.nan_to_num(LQf, nan=-1e9), PCUTS) == PAGE)
ringAll |= np.array(Image.fromarray(((~np.isnan(LQf)) * 255).astype('uint8')).filter(ImageFilter.MaxFilter(5))) > 0
img[ring & ~m] = (64, 44, 26)
LTf = LT[::-1, ::-1]; hot = (LTf == 2) | (LTf == 6)
slime = (LTf == 3) | (LTf == 7)
wet = lava & ~hot & ~slime
lava_ = lava & hot
img[lava_ & ~ring] = (178, 52, 22); img[lava_ & ring & ~m] = (120, 34, 16)
img[wet & ~ring] = (46, 92, 128); img[wet & ring & ~m] = (30, 60, 86)
img[lava & slime & ~ring] = (86, 130, 40)
if not NLV and os.environ.get('PLAN_UNDER', '0') == '1':
    # a path runs underneath: its outline drawn as a dashed line across the floor above (map 'tunnel' style)
    und = (Z - ZL[::-1, ::-1]) > 2.5
    und = np.array(Image.fromarray((und * 255).astype('uint8')).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(5))) > 0
    from scipy_free import label_
    ul_, uc_ = label_(und)
    und = np.isin(ul_, [k for k, n in uc_.items() if n * CELL * CELL >= float(os.environ.get('PLAN_UNDERMIN', '30'))])
    e = np.zeros_like(und)
    e[1:, :] |= und[1:, :] != und[:-1, :]; e[:, 1:] |= und[:, 1:] != und[:, :-1]
    e = np.array(Image.fromarray((e * 255).astype('uint8')).filter(ImageFilter.MaxFilter(3))) > 0
    ii, jj = np.indices(Z.shape)
    dash = e & m & ((((ii + jj) // 5) % 2) == 0)
    sh = np.array(Image.fromarray((und * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(3))) / 255.0
    rgb = rgb * (1 - 0.25 * sh)[..., None]
    rgb[dash] = (60, 36, 22)
    print('under cells', int(und.sum()), file=sys.stderr)
if False:
    # a path passing over another on this floor: soft darker shading that fades out, no stripes
    ov = (Z - ZL[::-1, ::-1]) > 2.5
    ovs = np.array(Image.fromarray((ov * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(6))) / 255.0
    rgb = rgb * (1 - 0.45 * np.clip(ovs * 1.6, 0, 1))[..., None]
    print('overlap cells', int(ov.sum()), file=sys.stderr)
if os.environ.get('PLAN_STAIRS', '0') == '1':
    # stairs and ramps: floor-plan step lines (a line every PLAN_TREAD yd of climb) where the floor slopes
    w_ = max(1, int(round(1.5 / CELL)))
    def bs_(a, w):
        c = np.cumsum(np.cumsum(np.pad(a, ((w + 1, w), (w + 1, w))), 0), 1)
        return c[2 * w + 1:, 2 * w + 1:] - c[:-2 * w - 1, 2 * w + 1:] - c[2 * w + 1:, :-2 * w - 1] + c[:-2 * w - 1, :-2 * w - 1]
    cn_ = bs_(m.astype(float), w_); zs_ = bs_(np.where(m, zf, 0), w_) / np.maximum(cn_, 1)
    g1, g2 = np.gradient(zs_); sl_ = np.hypot(g1, g2) / CELL
    st_ = m & (sl_ > float(os.environ.get('PLAN_STAIRSLOPE', '0.25'))) & (sl_ < 1.6)
    st_ = np.array(Image.fromarray((st_ * 255).astype('uint8')).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))) > 0
    lab2, cnt2 = None, None
    from scipy_free import label_
    lab2, cnt2 = label_(st_)
    climb = {}
    for k in cnt2:
        zz = zs_[lab2 == k]; climb[k] = zz.max() - zz.min()
    st_ = np.isin(lab2, [k for k in cnt2 if climb[k] >= 2.5 and cnt2[k] * CELL * CELL >= 6])
    # one clean symbol per flight: straight treads across the main climb direction; skip rubble (no steady direction)
    STAIRG = []; STAIRW = []
    for k in cnt2:
        if climb[k] < 2.5 or cnt2[k] * CELL * CELL < 6: continue
        rs, cs = np.nonzero(lab2 == k)
        gr, gc = g1[rs, cs].sum(), g2[rs, cs].sum(); mag = np.hypot(g1[rs, cs], g2[rs, cs]).sum()
        if mag == 0 or math.hypot(gr, gc) / mag < 0.75: continue
        STAIRG.append((rs, cs, gr / math.hypot(gr, gc), gc / math.hypot(gr, gc)))
        _ur, _uc = gr / math.hypot(gr, gc), gc / math.hypot(gr, gc); _pu = rs * _ur + cs * _uc; _run = (np.percentile(_pu, 98) - np.percentile(_pu, 2)) * CELL
        _ang = (math.degrees(math.atan2(_uc, -_ur)) + 360) % 360   # 0 = north (image up), 90 = east
        _dir = ['north', 'northeast', 'east', 'southeast', 'south', 'southwest', 'west', 'northwest'][int((_ang + 22.5) // 45) % 8]
        STAIRW.append({'x': round(x0 + (NX - 1 - rs.mean() + .5) * CELL, 1), 'y': round(y0 + (NY - 1 - cs.mean() + .5) * CELL, 1), 'z': round(float(zs_[rs, cs].mean()), 1), 'zlo': round(float(np.percentile(zs_[rs, cs], 3)), 1), 'zhi': round(float(np.percentile(zs_[rs, cs], 97)), 1), 'climb': round(float(climb[k]), 1), 'run': round(float(_run), 1), 'dir': _dir})
    print('stair flights', len(STAIRG), file=sys.stderr)
img[m] = rgb[m]
rr = np.flatnonzero(ringAll.any(1)); cc = np.flatnonzero(ringAll.any(0))
r0, c0 = rr[0], cc[0]; img = img[rr[0]:rr[-1] + 1, cc[0]:cc[-1] + 1]
H, W_ = img.shape[:2]; side = max(H, W_) + 12
can = np.zeros((side, side, 3)); can[:] = (22, 18, 14)
oy, ox = (side - H) // 2, (side - W_) // 2
can[oy:oy + H, ox:ox + W_] = img
im = Image.fromarray(np.clip(can, 0, 255).astype('uint8')).resize((1024, 1024), Image.LANCZOS)
from PIL import ImageDraw, ImageFont
f = 1024 / side
dr = ImageDraw.Draw(im)
def P(r, c): return ((c - c0 + ox + .5) * f, (r - r0 + oy + .5) * f)
if BASE == BASE and os.environ.get('PLAN_MARKS', '1') == '1' and not NLV:
    Bc = np.where(m, B, -99)
    # downhill arrows on ramps: smoothed floor height, slope between ~7 and ~40 degrees
    def boxsum(a, w):
        c = np.cumsum(np.cumsum(np.pad(a, ((w + 1, w), (w + 1, w))), 0), 1)
        return c[2 * w + 1:, 2 * w + 1:] - c[:-2 * w - 1, 2 * w + 1:] - c[2 * w + 1:, :-2 * w - 1] + c[:-2 * w - 1, :-2 * w - 1]
    w = int(round(3 / CELL))
    cnt = boxsum(m.astype(float), w); zs = boxsum(np.where(m, Z, 0), w) / np.maximum(cnt, 1)
    gy2, gx2 = np.gradient(zs)
    slope = np.hypot(gx2, gy2) / CELL
    print('slope pct', np.percentile(slope[m], [50, 75, 90, 97]), file=sys.stderr)
    full = cnt >= 0.9 * (2 * w + 1) ** 2   # away from walls
    ramp = m & full & (slope > float(os.environ.get("PLAN_RAMP", "0.3"))) & (slope < 0.85)
    stepc = int(round(float(os.environ.get("PLAN_ARROW", "22")) / CELL)); arrows = 0
    if os.environ.get('PLAN_ARROWS', '0') != '1': stepc = 10 ** 9
    for r in range(stepc // 2, Z.shape[0], stepc):
        for c in range(stepc // 2, Z.shape[1], stepc):
            # best ramp cell in this block
            blk = ramp[r - stepc // 2:r + stepc // 2, c - stepc // 2:c + stepc // 2]
            if blk.sum() < 0.2 * blk.size: continue
            ys, xs = np.nonzero(blk); k = len(ys) // 2
            rr, cc = r - stepc // 2 + ys[k], c - stepc // 2 + xs[k]
            dx, dy = -gx2[rr, cc], -gy2[rr, cc]; L_ = math.hypot(dx, dy)
            if L_ == 0: continue
            dx, dy = dx / L_, dy / L_
            x, y = P(rr, cc); h = 7
            tip = (x + dx * h, y + dy * h); tail = (x - dx * h, y - dy * h)
            left = (tip[0] - dx * 6 - dy * 5, tip[1] - dy * 6 + dx * 5); right = (tip[0] - dx * 6 + dy * 5, tip[1] - dy * 6 - dx * 5)
            for col, wd in (((30, 20, 14), 4), ((255, 248, 220), 2)):
                dr.line([tail, tip], fill=col, width=wd); dr.line([left, tip, right], fill=col, width=wd)
            arrows += 1
    # step numbers: one per sizeable patch of each band, at its most inside point
    seen = np.zeros(m.shape, bool); labels = 0; bestp = {}
    try: font = ImageFont.load_default(size=13)
    except Exception: font = ImageFont.load_default()
    H_, W2 = m.shape
    for r0_ in range(H_):
        row = Bc[r0_]
        for c0_ in np.flatnonzero((row > -99) & ~seen[r0_]):
            if seen[r0_, c0_]: continue
            k = Bc[r0_, c0_]; st = [(r0_, c0_)]; seen[r0_, c0_] = True; pts = []
            while st:
                y, x = st.pop(); pts.append((y, x))
                for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                    if 0 <= yy < H_ and 0 <= xx < W2 and not seen[yy, xx] and Bc[yy, xx] == k:
                        seen[yy, xx] = True; st.append((yy, xx))
            if len(pts) * CELL * CELL < 250: continue
            pa = np.array(pts); patch = np.zeros(m.shape, bool); patch[pa[:, 0], pa[:, 1]] = True
            # most-inside cell: erode until nearly gone
            pm = Image.fromarray((patch * 255).astype('uint8')); last = patch
            for _ in range(40):
                pm = pm.filter(ImageFilter.MinFilter(3)); e = np.array(pm) > 0
                if not e.any(): break
                last = e
            ys, xs = np.nonzero(last); yc, xc = ys[len(ys) // 2], xs[len(xs) // 2]
            if k not in bestp or len(pts) > bestp[k][0]: bestp[k] = (len(pts), yc, xc)
    for k, (_, yc, xc) in bestp.items():
            txt = '0' if k == 0 else ('+%d' % k if k > 0 else '%d' % k)
            x, y = P(yc, xc)
            dr.text((x, y), txt, font=font, anchor='mm', fill=(255, 250, 230), stroke_width=2, stroke_fill=(40, 26, 18))
            labels += 1
    print('arrows', arrows, 'labels', labels, file=sys.stderr)
if os.environ.get('PLAN_STAIRS', '0') == '1':
    sp_ = float(os.environ.get('PLAN_TREAD', '2.2')) / CELL
    for rs, cs, ur, uc in STAIRG:
        ang = round(math.atan2(ur, uc) / (math.pi / 4)) * (math.pi / 4)   # snap to the corridor: 8 directions
        ur, uc = math.sin(ang), math.cos(ang); vr, vc = -uc, ur
        pu = rs * ur + cs * uc; pv = rs * vr + cs * vc
        t0, t1 = np.percentile(pu, 2), np.percentile(pu, 98); a0, a1 = np.percentile(pv, 3), np.percentile(pv, 97)
        if (t1 - t0) * CELL < 4 or (a1 - a0) * CELL < 3: continue
        a0 += 0.8; a1 -= 0.8
        n_ = max(3, int(round((t1 - t0) / sp_)))
        for q_ in np.linspace(t0, t1, n_ + 1):
            pA = (q_ * ur + a0 * vr, q_ * uc + a0 * vc); pB = (q_ * ur + a1 * vr, q_ * uc + a1 * vc)
            dr.line([P(*pA), P(*pB)], fill=(52, 34, 20), width=2)
im.convert('RGBA').save(outbase + '.tga')
# corner in world: pixel (0,0) of canvas = row oy-> i index
top = x0 + (NX + oy - r0) * CELL        # north edge of canvas
left = y0 + (NY + ox - c0) * CELL
ypp = side * CELL / 1024
pv = im.convert('RGB'); from PIL import ImageDraw; d = ImageDraw.Draw(pv)
for nm, sx, sy, sz in spawns:
    px, py = (left - sy) / ypp, (top - sx) / ypp
    d.ellipse((px - 4, py - 4, px + 4, py + 4), outline=(255, 0, 0), width=2); d.text((px + 6, py - 6), nm, fill=(255, 255, 0))
pv.save(outbase + '_mark.png')
print(json.dumps({'top': round(top, 3), 'left': round(left, 3), 'ypp': round(ypp, 6), 'zlo': float(lo), 'zhi': float(hi), 'bands': bands, 'cuts': cuts, 'links': links, 'plinks': (PLINKS if PAGE is not None else []), 'stairs': (STAIRW if os.environ.get('PLAN_STAIRS', '0') == '1' else [])}))
