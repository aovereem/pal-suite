# Blender (bpy module, headless) walkable map for a large area, built in blocks and stitched.
# Each block gets its own BVH (terrain with holes + cave/tunnel/building models near it) and scans
# every column of a shared global grid, so neighbouring blocks agree exactly on their border.
#   standing spot: surface with normal z >= NZ, HEAD yd of head room, not under lava/slime;
#   swim flag: under water deeper than SWIM yd;
#   link: 8 neighbours, height step <= STEP per yd, no wall between (rays across at knee and chest height).
# Usage: python3 walk_tiles.py <area.npz> xmin xmax ymin ymax <out.npz> [cell=1.0] [workers=4]
import sys, time, os
import numpy as np
from multiprocessing import Pool
import bpy  # loads Blender, which provides mathutils
from mathutils import Vector
from mathutils.bvhtree import BVHTree

TILE = 1600.0 / 3; TCELL = TILE / 128; ORIGIN = 32 * TILE
NZ, HEAD, STEP, SWIM, BLOCK = 0.64, 2.0, 1.0, 1.6, 200
src = sys.argv[1]; X0, X1, Y0, Y1 = map(float, sys.argv[2:6]); OUT = sys.argv[6]
CELL = float(sys.argv[7]) if len(sys.argv) > 7 else 1.0; NW = int(sys.argv[8]) if len(sys.argv) > 8 else 4
NI, NJ = int((X1 - X0) / CELL), int((Y1 - Y0) / CELL)
t0 = time.time(); d = np.load(src)

# ---------- all triangles (world coords) + kind (0 terrain, 1 model) ----------
tris, kind = [], []
LQ = np.full((NI, NJ), np.nan, np.float32); LB = np.zeros((NI, NJ), bool)
gi, gj = np.mgrid[0:NI, 0:NJ]; gx = X0 + (gi + .5) * CELL; gy = Y0 + (gj + .5) * CELL
gtx = ((ORIGIN - gy) // TILE).astype(int); gty = ((ORIGIN - gx) // TILE).astype(int)
gc = (((ORIGIN - gy) % TILE) / TCELL).astype(int).clip(0, 127); gr = (((ORIGIN - gx) % TILE) / TCELL).astype(int).clip(0, 127)
for k in d.files:
    if not k.startswith('tH_'): continue
    s = k[3:]; tx, ty = map(int, s.split('_'))
    H, M, hole = d['tH_' + s], d['tM_' + s], d['tHole_' + s]
    r, c = np.mgrid[0:128, 0:128]
    xa, xb = ORIGIN - ty * TILE - r * TCELL, ORIGIN - ty * TILE - (r + 1) * TCELL
    ya, yb = ORIGIN - tx * TILE - c * TCELL, ORIGIN - tx * TILE - (c + 1) * TCELL
    xm, ym = (xa + xb) / 2, (ya + yb) / 2
    keep = ~hole & ~np.isnan(M) & (xm > X0 - 20) & (xm < X1 + 20) & (ym > Y0 - 20) & (ym < Y1 + 20)
    A = np.stack([xa, ya, H[:-1, :-1]], -1); B_ = np.stack([xa, yb, H[:-1, 1:]], -1)
    C_ = np.stack([xb, yb, H[1:, 1:]], -1); D_ = np.stack([xb, ya, H[1:, :-1]], -1); Mm = np.stack([xm, ym, M], -1)
    for p, q in ((A, B_), (B_, C_), (C_, D_), (D_, A)):
        t = np.stack([p[keep], q[keep], Mm[keep]], 1); tris.append(t); kind.append(np.zeros(len(t), np.int8))
    if 'tLiqH_' + s in d.files:
        sel = (gtx == tx) & (gty == ty)
        LQ[sel] = d['tLiqH_' + s][gr[sel], gc[sel]]; LB[sel] = d['tLiqBad_' + s][gr[sel], gc[sel]] > 0
for k in d.files:
    if k.startswith('w_') or k.startswith('wi_') or k == 'p_all':     # models (kind 1) and props (kind 2)
        t = d[k].astype(np.float64); m = t.mean(1)
        sel = (m[:, 0] > X0 - 60) & (m[:, 0] < X1 + 60) & (m[:, 1] > Y0 - 60) & (m[:, 1] < Y1 + 60)
        tris.append(t[sel]); kind.append(np.full(int(sel.sum()), 2 if k == 'p_all' else 1, np.int8))
    if k.startswith('l_'):          # model liquid: 4.17-yd squares around each point
        for x, y, h, bad in d[k]:
            i0, i1 = int((x - 2.1 - X0) / CELL), int((x + 2.1 - X0) / CELL) + 1
            j0, j1 = int((y - 2.1 - Y0) / CELL), int((y + 2.1 - Y0) / CELL) + 1
            i0, j0 = max(i0, 0), max(j0, 0); i1, j1 = min(i1, NI), min(j1, NJ)
            if i0 >= i1 or j0 >= j1: continue
            blk = LQ[i0:i1, j0:j1]; upd = np.isnan(blk) | (blk < h)
            blk[upd] = h; LB[i0:i1, j0:j1][upd] = bad > 0
del gi, gj, gx, gy, gtx, gty, gc, gr
T = np.concatenate(tris); K = np.concatenate(kind); del tris
TMIN = T.min(1); TMAX = T.max(1); TOP = float(np.nanmax(T[..., 2])) + 5
print('triangles %d (models+props %d), liquid cells %d, %.1fs' % (len(T), int((K > 0).sum()), int((~np.isnan(LQ)).sum()), time.time() - t0), flush=True)

def block(args):
    bi, bj = args
    i0, i1 = bi * BLOCK, min(NI, (bi + 1) * BLOCK); j0, j1 = bj * BLOCK, min(NJ, (bj + 1) * BLOCK)
    xa, xb = X0 + (i0 - 2) * CELL - 4, X0 + (i1 + 2) * CELL + 4; ya, yb = Y0 + (j0 - 2) * CELL - 4, Y0 + (j1 + 2) * CELL + 4
    sel = np.flatnonzero((TMAX[:, 0] > xa) & (TMIN[:, 0] < xb) & (TMAX[:, 1] > ya) & (TMIN[:, 1] < yb))
    if not len(sel): return None
    S = T[sel]; V = S.reshape(-1, 3)
    bvh = BVHTree.FromPolygons([(-v[1], v[0], v[2]) for v in V.tolist()], [(3 * a, 3 * a + 1, 3 * a + 2) for a in range(len(S))], epsilon=0.0)
    Ks = K[sel]; DOWN = Vector((0, 0, -1)); UP = Vector((0, 0, 1)); EPS = Vector((0, 0, 0.05))
    cols = {}
    for i in range(max(i0 - 1, 0), min(i1 + 1, NI)):
        x = X0 + (i + .5) * CELL
        for j in range(max(j0 - 1, 0), min(j1 + 1, NJ)):
            y = Y0 + (j + .5) * CELL; o = Vector((-y, x, TOP)); lst = []
            lq = LQ[i, j]; lb = LB[i, j]
            while True:
                p, nrm, fi, _ = bvh.ray_cast(o, DOWN)
                if p is None: break
                if abs(nrm.z) >= NZ and bvh.ray_cast(p + EPS, UP, HEAD)[0] is None:
                    z = p.z; sw = 0
                    if lq == lq and lq > z and lq - z < 40:
                        if lb: o = p - EPS; continue          # lava / slime
                        if lq - z > SWIM: sw = 1
                    lst.append((z, int(Ks[fi]), sw))
                o = p - EPS
            if lst: cols[(i, j)] = lst
    nodes, edges = [], []
    def wall(xa_, ya_, za, xb_, yb_, zb):
        for h in (0.6, 1.4):
            s = Vector((-ya_, xa_, za + h)); e = Vector((-yb_, xb_, zb + h)); dv = e - s
            if bvh.ray_cast(s, dv.normalized(), dv.length)[0] is not None: return True
        return False
    for (i, j), lst in cols.items():
        if not (i0 <= i < i1 and j0 <= j < j1): continue
        x, y = X0 + (i + .5) * CELL, Y0 + (j + .5) * CELL
        for z, m, sw in lst:
            nodes.append((i, j, z, m, sw))
            for di, dj in ((1, 0), (0, 1), (1, 1), (1, -1), (-1, 0), (0, -1), (-1, -1), (-1, 1)):
                if di < 0 or (di == 0 and dj < 0):     # backward links only across the block edge
                    if i0 <= i + di < i1 and j0 <= j + dj < j1: continue
                nb = cols.get((i + di, j + dj))
                if not nb: continue
                lim = STEP * CELL * (1.4142 if di and dj else 1)
                for z2, m2, sw2 in nb:
                    if abs(z2 - z) <= lim and not wall(x, y, z, x + di * CELL, y + dj * CELL, z2):
                        edges.append((i, j, z, i + di, j + dj, z2))
    return np.array(nodes, np.float64).reshape(-1, 5), np.array(edges, np.float32).reshape(-1, 6)

jobs = [(a, b) for a in range((NI + BLOCK - 1) // BLOCK) for b in range((NJ + BLOCK - 1) // BLOCK)]
with Pool(NW) as pool:
    res = [r for r in pool.imap_unordered(block, jobs) if r is not None]
N = np.concatenate([r[0] for r in res]); E = np.concatenate([r[1] for r in res])
print('blocks %d, spots %d, link candidates %d, %.1fs' % (len(jobs), len(N), len(E), time.time() - t0), flush=True)
# stitch: node key = column + height in 1/8 yd; links matched to the nearest key in the other column
ZQ = lambda z: np.round((z + 5000) * 8).astype(np.int64)
key = (N[:, 0].astype(np.int64) << 34) | (N[:, 1].astype(np.int64) << 19) | ZQ(N[:, 2])
o = np.argsort(key); key = key[o]; N = N[o]
def find(i, j, z):
    base = (i.astype(np.int64) << 34) | (j.astype(np.int64) << 19)
    zq = ZQ(z); out = np.full(len(z), -1)
    for dz in (0, -1, 1, -2, 2):
        k = base | (zq + dz); p = np.searchsorted(key, k).clip(0, len(key) - 1)
        hit = (key[p] == k) & (out < 0); out[hit] = p[hit]
    return out
a = find(E[:, 0], E[:, 1], E[:, 2]); b = find(E[:, 3], E[:, 4], E[:, 5])
ok = (a >= 0) & (b >= 0); a, b = a[ok], b[ok]
pr = np.unique(np.stack([np.minimum(a, b), np.maximum(a, b)], 1), axis=0)
pr = pr[pr[:, 0] != pr[:, 1]]
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
G = coo_matrix((np.ones(len(pr)), (pr[:, 0], pr[:, 1])), shape=(len(N), len(N))).tocsr()
nc, comp = connected_components(G, directed=False)
u, cnt = np.unique(comp, return_counts=True)
print('links %d, pieces %d, largest %s, %.1fs' % (len(pr), nc, sorted(cnt)[-5:], time.time() - t0), flush=True)
np.savez_compressed(OUT, nodes=N.astype(np.float32), edges=pr.astype(np.int32), comp=comp.astype(np.int32), area=np.array([X0, X1, Y0, Y1, CELL]))
print('saved', OUT, flush=True)
