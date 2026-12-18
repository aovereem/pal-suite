# Blender (bpy as a Python module, headless) walkable-surface pass for MapPal.
# Builds one scene from the game's terrain (holes cut out) + cave/tunnel models, then:
#  1. casts rays down every column (CELL yd) through ALL layers -> every surface you could stand on,
#  2. keeps surfaces flat enough (normal z >= NZ) with head room (ray up),
#  3. links neighbours when the height step is small and no wall blocks the way (ray across at knee/chest height),
#  4. writes the walk graph (npz) for MapPal's build step.
# Usage: python3 walk.py <area.npz> xmin xmax ymin ymax <out.npz>
import sys, math, time
import numpy as np
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

TILE = 1600.0 / 3; TCELL = TILE / 128; ORIGIN = 32 * TILE
CELL = 0.75; NZ = 0.64; HEAD = 2.0; STEP = 1.0; RADIUS = 0.4
src = sys.argv[1]; X0, X1, Y0, Y1 = map(float, sys.argv[2:6]); OUT = sys.argv[6]
d = np.load(src); t0 = time.time()

# ---------- one triangle soup: terrain (4 tris per cell around its middle point) + models ----------
tris = []; kind = []   # kind 0 terrain, 1 model
for k in d.files:
    if not k.startswith('tH_'): continue
    tx, ty = map(int, k[3:].split('_'))
    H, M, hole = d['tH_' + k[3:]], d['tM_' + k[3:]], d['tHole_' + k[3:]]
    r, c = np.mgrid[0:128, 0:128]
    wx = lambda rr: ORIGIN - ty * TILE - rr * TCELL
    wy = lambda cc: ORIGIN - tx * TILE - cc * TCELL
    keep = ~hole & ~np.isnan(M)
    xa, xb = wx(r), wx(r + 1); ya, yb = wy(c), wy(c + 1); xm, ym = wx(r + .5), wy(c + .5)
    keep &= (np.maximum(xa, xb) > X0 - 10) & (np.minimum(xa, xb) < X1 + 10) & (np.maximum(ya, yb) > Y0 - 10) & (np.minimum(ya, yb) < Y1 + 10)
    A = np.stack([xa, ya, H[:-1, :-1]], -1); B = np.stack([xa, yb, H[:-1, 1:]], -1)
    C = np.stack([xb, yb, H[1:, 1:]], -1); D_ = np.stack([xb, ya, H[1:, :-1]], -1); Mm = np.stack([xm, ym, M], -1)
    for p, q in ((A, B), (B, C), (C, D_), (D_, A)):
        t = np.stack([p[keep], q[keep], Mm[keep]], 1); tris.append(t); kind.append(np.zeros(len(t), np.int8))
for k in d.files:
    if k.startswith('w_'):
        t = d[k].astype(np.float64)
        c_ = t.mean(1)
        sel = (c_[:, 0] > X0 - 50) & (c_[:, 0] < X1 + 50) & (c_[:, 1] > Y0 - 50) & (c_[:, 1] < Y1 + 50)
        tris.append(t[sel]); kind.append(np.ones(sel.sum(), np.int8))
T = np.concatenate(tris); K = np.concatenate(kind)
print('triangles', len(T), 'terrain', int((K == 0).sum()), 'models', int((K == 1).sum()))

# Blender scene: x_b = -worldY (east), y_b = worldX (north), so a top view reads like the game map
V = np.stack([-T[..., 1], T[..., 0], T[..., 2]], -1).reshape(-1, 3)
mesh = bpy.data.meshes.new('area'); n = len(T)
mesh.vertices.add(len(V)); mesh.vertices.foreach_set('co', V.ravel().astype(np.float32))
mesh.loops.add(n * 3); mesh.loops.foreach_set('vertex_index', np.arange(n * 3, dtype=np.int32))
mesh.polygons.add(n); mesh.polygons.foreach_set('loop_start', np.arange(0, n * 3, 3, dtype=np.int32))
mesh.update(); mesh.validate()
ob = bpy.data.objects.new('area', mesh); bpy.context.scene.collection.objects.link(ob)
mesh.attributes.new('kind', 'INT', 'FACE').data.foreach_set('value', K.astype(np.int32))
bvh = BVHTree.FromPolygons([tuple(v) for v in V], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(n)], epsilon=0.0)
print('scene built %.1fs' % (time.time() - t0))

# ---------- 1+2: every standable surface per column ----------
NI = int((X1 - X0) / CELL); NJ = int((Y1 - Y0) / CELL)
TOP = float(T[..., 2].max()) + 5; DOWN = Vector((0, 0, -1)); UP = Vector((0, 0, 1))
nodes = []   # (i, j, z, from_model)
for i in range(NI):
    x = X0 + (i + .5) * CELL
    for j in range(NJ):
        y = Y0 + (j + .5) * CELL
        o = Vector((-y, x, TOP))
        while True:
            hit = bvh.ray_cast(o, DOWN)
            if hit[0] is None: break
            p, nrm, fi = hit[0], hit[1], hit[2]
            nz = abs(nrm.z)
            if nz >= NZ:
                h2 = bvh.ray_cast(p + Vector((0, 0, 0.05)), UP, HEAD)
                if h2[0] is None:
                    nodes.append((i, j, p.z, int(K[fi])))
            o = p - Vector((0, 0, 0.05))
print('surfaces', len(nodes), '%.1fs' % (time.time() - t0))

# ---------- 3: links ----------
N = np.array(nodes, dtype=np.float64)
col = {}
for idx, (i, j, z, m) in enumerate(nodes): col.setdefault((i, j), []).append(idx)
def clear(a, b):
    # no wall between two neighbouring standing spots: rays across at 0.6 and 1.4 yd up
    pa = Vector((-(Y0 + (N[a, 1] + .5) * CELL), X0 + (N[a, 0] + .5) * CELL, 0)); pb = Vector((-(Y0 + (N[b, 1] + .5) * CELL), X0 + (N[b, 0] + .5) * CELL, 0))
    for hgt in (0.6, 1.4):
        s = pa + Vector((0, 0, N[a, 2] + hgt)); e = pb + Vector((0, 0, N[b, 2] + hgt)); dv = e - s
        if bvh.ray_cast(s, dv.normalized(), dv.length)[0] is not None: return False
    return True
E = []
for idx, (i, j, z, m) in enumerate(nodes):
    for di, dj in ((1, 0), (0, 1), (1, 1), (1, -1)):
        for o in col.get((i + di, j + dj), ()):
            dz = abs(N[o, 2] - z)
            if dz <= STEP * (1.4142 if di and dj else 1) and clear(idx, o): E.append((idx, o))
E = np.array(E, dtype=np.int64)
print('links', len(E), '%.1fs' % (time.time() - t0))

# components (union-find)
par = np.arange(len(N))
def f(a):
    while par[a] != a: par[a] = par[par[a]]; a = par[a]
    return a
for a, b in E:
    ra, rb = f(a), f(b)
    if ra != rb: par[ra] = rb
comp = np.array([f(a) for a in range(len(N))])
u, cnt = np.unique(comp, return_counts=True)
print('pieces', len(u), 'largest', sorted(cnt)[-5:])
np.savez_compressed(OUT, nodes=N, edges=E, comp=comp, area=np.array([X0, X1, Y0, Y1, CELL]))
bpy.ops.wm.save_as_mainfile(filepath=OUT.replace('.npz', '.blend'))
print('done %.1fs' % (time.time() - t0))
