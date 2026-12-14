# Walkable map inside a city building (WMO), e.g. Undercity, for MapPal.
# Usage: python3 build_indoor.py <Data> <buildcfg> <wmo FDID> <cx> <cy> <cz> <yaw> <out.lua> <name> <uiMapID>
# (cx, cy, cz, yaw) = the building's placement (world yards, degrees) from the ADT.
# Cells of 1.5 yd; in each, every floor with head room is a node; neighbours link when the
# step between them is small (stairs, ramps). Walls fill the cells they pass through.
import sys, os, math, struct, time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from casc import Casc
import wmo
D, CFG, FD = sys.argv[1], sys.argv[2], int(sys.argv[3])
CX, CY, CZ, YAW = map(float, sys.argv[4:8]); OUT, NAME, UIMAP = sys.argv[8], sys.argv[9], int(sys.argv[10])
CELL = 1.5; STEP = 1.3; HEAD = 2.0; FOOT = 0.9; FLOOR_NZ = 0.64
t0 = time.time()
c = Casc(D, CFG)
n, gf = wmo.root_groups(c, FD)
th = math.radians(YAW + 180); ct, st = math.cos(th), math.sin(th)
F, W = [], []   # floor tris, other tris: arrays of 3 world points
for f in gf:
    v, t = wmo.group_tris(c, f)
    if not t: continue
    V = np.array(v, dtype=np.float64)
    wx = CX + V[:, 0] * ct - V[:, 1] * st
    wy = CY + V[:, 0] * st + V[:, 1] * ct
    V = np.stack([wx, wy, CZ + V[:, 2]], 1)
    T = np.array([(a, b, cc) for a, b, cc, fl, mat in t if not fl or (fl & 0x08) or ((fl & 0x20) and not (fl & 0x04))])
    if not len(T): continue
    P = V[T]   # (n,3,3)
    nrm = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    l = np.linalg.norm(nrm, axis=1); ok = l > 1e-9
    nz = np.zeros(len(P)); nz[ok] = nrm[ok, 2] / l[ok]
    F.append(P[nz >= FLOOR_NZ].astype(np.float32)); W.append(P[nz < FLOOR_NZ].astype(np.float32))
F = np.concatenate(F); W = np.concatenate(W)
print('floor tris', len(F), 'other', len(W), '%.0fs' % (time.time() - t0), file=sys.stderr)
mn = np.minimum(F.reshape(-1, 3).min(0), W.reshape(-1, 3).min(0)); mx = np.maximum(F.reshape(-1, 3).max(0), W.reshape(-1, 3).max(0))
x0, y0 = float(mn[0]), float(mn[1])
NX = int((mx[0] - x0) / CELL) + 1; NY = int((mx[1] - y0) / CELL) + 1
print('grid', NX, NY, file=sys.stderr)
def sample_cols(tris, spacing):
    """Points spread over each triangle about `spacing` apart, as (column key, z), in small batches."""
    ks, zs = [], []
    def put(p):
        i = ((p[:, 0] - x0) / CELL).astype(np.int32); j = ((p[:, 1] - y0) / CELL).astype(np.int32)
        k = i * NY + j
        # one sample per column per 0.25 yd is plenty
        q = np.unique(k.astype(np.int64) * 8192 + np.clip(((p[:, 2] + 1000) * 4).astype(np.int64), 0, 8191))
        ks.append((q // 8192).astype(np.int32)); zs.append(((q % 8192) / 4.0 - 1000).astype(np.float32))
    put(tris.mean(1))
    e = np.maximum(np.linalg.norm(tris[:, 1] - tris[:, 0], axis=1), np.maximum(np.linalg.norm(tris[:, 2] - tris[:, 0], axis=1), np.linalg.norm(tris[:, 2] - tris[:, 1], axis=1)))
    k = np.ceil(e / spacing).astype(int)
    for kk in np.unique(k):
        if kk <= 1: continue
        sel = tris[k == kk]
        for i in range(kk + 1):
            for j in range(kk + 1 - i):
                a, b = i / kk, j / kk
                put(sel[:, 0] * (1 - a - b) + sel[:, 1] * a + sel[:, 2] * b)
    k = np.concatenate(ks); z = np.concatenate(zs)
    q = np.unique(k.astype(np.int64) * 8192 + ((z + 1000) * 4).astype(np.int64))
    return (q // 8192).astype(np.int64), ((q % 8192) / 4.0 - 1000)
key, fz = sample_cols(F, CELL * 0.6)
wk, wz = sample_cols(W, 0.6)
del F, W
print('samples', len(key), len(wk), '%.0fs' % (time.time() - t0), file=sys.stderr)
floors = {}
prevk, prevz = -1, -1e9
for k, z in zip(key.tolist(), fz.tolist()):
    if k == prevk and z - prevz < 0.6:
        continue
    floors.setdefault(k, []).append(z); prevk, prevz = k, z
obst = {}
starts = np.flatnonzero(np.r_[True, wk[1:] != wk[:-1]])
ends = np.r_[starts[1:], len(wk)]
for s_, e_ in zip(starts.tolist(), ends.tolist()): obst[int(wk[s_])] = wz[s_:e_]
# floors that are also ceilings of something: floor triangles above count as obstacles too
for k, zs in floors.items():
    if len(zs) > 1:
        extra = np.array(zs)
        obst[k] = np.sort(np.concatenate([obst.get(k, np.array([])), extra]))
nodes = {}   # (i,j) -> list of heights (valid)
for k, zs in floors.items():
    ob = obst.get(k)
    good = []
    for z in zs:
        if ob is not None and len(ob):
            lo, hi = np.searchsorted(ob, z + FOOT), np.searchsorted(ob, z + HEAD)
            if hi > lo: continue
        good.append(z)
    if good: nodes[(k // NY, k % NY)] = good
print('nodes', sum(len(v) for v in nodes.values()), '%.0fs' % (time.time() - t0), file=sys.stderr)
DIRS = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]
# keep the biggest connected parts only (drops roof bits and stray ledges)
idx = {}
for (i, j), zs in nodes.items():
    for a, z in enumerate(zs): idx[(i, j, a)] = len(idx)
def neigh(i, j, z):
    for d, (di, dj) in enumerate(DIRS):
        zs = nodes.get((i + di, j + dj))
        if not zs: continue
        best = min(range(len(zs)), key=lambda a: abs(zs[a] - z))
        if abs(zs[best] - z) <= STEP * (1.414 if di and dj else 1):
            if di and dj and not (nodes.get((i + di, j)) and nodes.get((i, j + dj))): continue
            yield d, (i + di, j + dj, best)
comp = {}; sizes = []
for k0 in idx:
    if k0 in comp: continue
    cid = len(sizes); comp[k0] = cid; stack = [k0]; n_ = 0
    while stack:
        i, j, a = stack.pop(); n_ += 1
        for d, nb in neigh(i, j, nodes[(i, j)][a]):
            if nb not in comp: comp[nb] = cid; stack.append(nb)
    sizes.append(n_)
# Lifts (from the server's elevator spawns) and the parts of the building they join.
LIFTS = {7675285: [(1596.15, 291.8), (1544.24, 240.77), (1595.26, 188.64)]}.get(FD, [])
LIFT_LOW, LIFT_SECS, LIFT_NAME = -41.0, 25, 'Undervator'
def nearest(x, y, lo, hi, reach):
    ci, cj = int((x - x0) / CELL), int((y - y0) / CELL); best = None
    r = int(reach / CELL) + 1
    for di in range(-r, r + 1):
        for dj in range(-r, r + 1):
            for a_, z in enumerate(nodes.get((ci + di, cj + dj), [])):
                d = math.hypot(di, dj) * CELL
                if lo <= z <= hi and d <= reach and (best is None or d < best[0]): best = (d, (ci + di, cj + dj, a_), z)
    return best
lifts = []
keep = set()
for (lx, ly) in LIFTS:
    lo = nearest(lx, ly, LIFT_LOW - 3, LIFT_LOW + 3, 10); hi = nearest(lx, ly, 50, 66, 12)
    print('lift', lx, ly, lo and lo[0], hi and (hi[0], hi[2]), file=sys.stderr)
    if lo and hi:
        keep.add(comp[lo[1]]); keep.add(comp[hi[1]])
        lifts.append((x0 + (hi[1][0] + .5) * CELL, y0 + (hi[1][1] + .5) * CELL, hi[2], x0 + (lo[1][0] + .5) * CELL, y0 + (lo[1][1] + .5) * CELL, lo[2]))
if not keep: keep = {cid for cid, s in enumerate(sizes) if s >= 300}
print('parts', len(sizes), 'kept', len(keep), 'nodes kept', sum(sizes[c_] for c_ in keep), '%.0fs' % (time.time() - t0), file=sys.stderr)
# Doors: where a kept part meets the open ground (terrain height within 1 yd), the spot farthest from the lifts.
TILE = 1600.0 / 3; CELLT = TILE / 128; ORIGIN = 32 * TILE; WORKD = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'work0')
HT = {}
def ground(wx, wy):
    col, row = int((ORIGIN - wy) / CELLT), int((ORIGIN - wx) / CELLT); k = (col // 128, row // 128)
    if k not in HT:
        f = os.path.join(WORKD, 'h_%d_%d.npy' % k); HT[k] = np.load(f).astype(np.float32) if os.path.exists(f) else None
    return None if HT[k] is None else float(HT[k][row % 128, col % 128])
cx_ = sum(l[0] for l in lifts) / max(1, len(lifts)); cy_ = sum(l[1] for l in lifts) / max(1, len(lifts))
doors = {}
for (i, j, a_), cid in comp.items():
    if cid not in keep: continue
    z = nodes[(i, j)][a_]; x, y = x0 + (i + .5) * CELL, y0 + (j + .5) * CELL
    g_ = ground(x, y)
    if g_ is None or abs(g_ - z) > 1.0: continue
    d = math.hypot(x - cx_, y - cy_)
    if cid not in doors or d > doors[cid][0]: doors[cid] = (d, x, y, z)
doors = [v[1:] for v in doors.values()]
print('doors', doors, file=sys.stderr)
# encode: rows of columns; per column: count, then per node: height (2 chars, 0.25 yd from zmin), 8-bit link mask (2 chars)
A = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+/'
zmin = min(z for zs in nodes.values() for z in zs)
rows = []
for i in range(NX):
    s = []
    for j in range(NY):
        zs = nodes.get((i, j), [])
        live = [a for a in range(len(zs)) if comp.get((i, j, a)) in keep]
        s.append(A[len(live)])
        for a in live:
            q = min(4095, int(round((zs[a] - zmin) / 0.25)))
            m = 0
            for d, nb in neigh(i, j, zs[a]):
                if comp.get(nb) in keep: m |= 1 << d
            s.append(A[q // 64] + A[q % 64] + A[m // 64] + A[m % 64])
    rows.append(''.join(s))
with open(OUT, 'w', newline='\n') as f:
    f.write('-- Generated by MapPal tools/terrain/build_indoor.py from Forever\'s building files. Do not edit.\n')
    f.write('-- Walkable floors inside %s: rows of %.1f-yd columns; per column a count, then per floor\n' % (NAME, CELL))
    f.write('-- height (2 chars, 0.25 yd steps above zmin) and links to the 8 neighbours (2 chars, bit = direction).\n')
    f.write('local _, ns = ...\nns.indoor = ns.indoor or {}\n')
    f.write('ns.indoor[%d] = { name = "%s", inst = 0, x0 = %.3f, y0 = %.3f, cell = %.2f, zmin = %.3f, nx = %d, ny = %d, rows = {\n' % (UIMAP, NAME, x0, y0, CELL, zmin, NX, NY))
    for r in rows: f.write('"%s",\n' % r)
    f.write('},\n  lifts = {\n')
    for l in lifts: f.write('    { %.1f, %.1f, %.1f, %.1f, %.1f, %.1f, %d, "%s" },\n' % (l + (LIFT_SECS, LIFT_NAME)))
    f.write('  },\n  doors = {\n')
    for d in doors: f.write('    { %.1f, %.1f, %.1f },\n' % d)
    f.write('  },\n}\n')
print('wrote', OUT, os.path.getsize(OUT), '%.0fs' % (time.time() - t0), file=sys.stderr)
