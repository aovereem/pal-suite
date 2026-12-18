# Big stitched picture of a walk graph (Blender Cycles, CPU, headless, top-down orthographic).
#   ground you can walk to: green->tan by height;  walkable but cut off from the main area: purple;
#   too steep: dark rock;  water blue, lava orange;  caves/tunnels/buildings: warm, with the rock above cut away;
#   routes: yellow lines.
# Usage: python3 render_big.py <area.npz> <walk.npz> <out.png> <px_per_yd> [route.npy ...]
import sys, math, time
import numpy as np
import bpy
src, walk, OUT, PPY = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4]); routes = sys.argv[5:]
TILE = 1600.0 / 3; TCELL = TILE / 128; ORIGIN = 32 * TILE; t0 = time.time()
d = np.load(src); w = np.load(walk); X0, X1, Y0, Y1, C = w['area']; N = w['nodes'].astype(np.float64); comp = w['comp']
NI, NJ = int((X1 - X0) / C), int((Y1 - Y0) / C)
u, cnt = np.unique(comp, return_counts=True); main = u[np.argmax(cnt)]
ZQ = lambda z: np.round((z + 5000) * 8).astype(np.int64)
key = (N[:, 0].astype(np.int64) << 34) | (N[:, 1].astype(np.int64) << 19) | ZQ(N[:, 2])
def node_near(x, y, z, tol):
    i = ((x - X0) / C).astype(np.int64); j = ((y - Y0) / C).astype(np.int64)
    inside = (i >= 0) & (i < NI) & (j >= 0) & (j < NJ)
    base = (i << 34) | (j << 19); zq = ZQ(z); res = np.full(len(x), -1)
    p = np.searchsorted(key, base | zq)
    for q in (p - 1, p):
        q = q.clip(0, len(key) - 1); same = (key[q] >> 19) == (base >> 19)
        ok = same & inside & (np.abs((key[q] & ((1 << 19) - 1)) - zq) <= tol * 8) & (res < 0)
        res[ok] = q[ok]
    return res
# model floor tops per 4x4 block -> cut the terrain lying over a tunnel/cave
FT = np.full((NI // 4 + 3, NJ // 4 + 3), -1e9)
mf = N[(N[:, 3] == 1) | (N[:, 3] == 3)]  # model floors only (props don't cut terrain)
np.maximum.at(FT, ((mf[:, 0] // 4).astype(int) + 1, (mf[:, 1] // 4).astype(int) + 1), mf[:, 2])
FT2 = FT.copy()
for a in (-1, 0, 1):
    for b in (-1, 0, 1): FT2[1:-1, 1:-1] = np.maximum(FT2[1:-1, 1:-1], FT[1 + a:FT.shape[0] - 1 + a, 1 + b:FT.shape[1] - 1 + b])
terr, liq = [], []
for k in d.files:
    if not k.startswith('tH_'): continue
    s = k[3:]; tx, ty = map(int, s.split('_')); H, M, hole = d['tH_' + s], d['tM_' + s], d['tHole_' + s]
    r, c = np.mgrid[0:128, 0:128]
    xa, xb = ORIGIN - ty * TILE - r * TCELL, ORIGIN - ty * TILE - (r + 1) * TCELL
    ya, yb = ORIGIN - tx * TILE - c * TCELL, ORIGIN - tx * TILE - (c + 1) * TCELL
    xm, ym = (xa + xb) / 2, (ya + yb) / 2
    box = (xm > X0) & (xm < X1) & (ym > Y0) & (ym < Y1)
    keep = ~hole & ~np.isnan(M) & box
    A = np.stack([xa, ya, H[:-1, :-1]], -1); B_ = np.stack([xa, yb, H[:-1, 1:]], -1)
    C_ = np.stack([xb, yb, H[1:, 1:]], -1); D_ = np.stack([xb, ya, H[1:, :-1]], -1); Mm = np.stack([xm, ym, M], -1)
    for p, q in ((A, B_), (B_, C_), (C_, D_), (D_, A)): terr.append(np.stack([p[keep], q[keep], Mm[keep]], 1))
    if 'tLiqH_' + s in d.files:
        lh, lb = d['tLiqH_' + s], d['tLiqBad_' + s]; ok = ~np.isnan(lh) & box & (lh > np.nan_to_num(M, nan=-1e9) - 0.5)
        for xx, yy, hh, bb in zip(xa[ok], ya[ok], lh[ok], lb[ok]): liq.append((xx, yy, xx - TCELL, yy - TCELL, hh, bb))
for k in d.files:
    if k.startswith('l_'):
        for x, y, h, bb in d[k]:
            if X0 < x < X1 and Y0 < y < Y1: liq.append((x + 2.08, y + 2.08, x - 2.08, y - 2.08, h, bb))
terr = np.concatenate(terr); cen = terr.mean(1)
fi_, fj_ = ((cen[:, 0] - X0) / C // 4).astype(int) + 1, ((cen[:, 1] - Y0) / C // 4).astype(int) + 1
ft = FT2[fi_.clip(0, FT2.shape[0] - 1), fj_.clip(0, FT2.shape[1] - 1)]
terr = terr[~((ft > -1e8) & (cen[:, 2] > ft + 3))]; cen = terr.mean(1)
nn = node_near(cen[:, 0], cen[:, 1], cen[:, 2], 2.0)
cat = np.where(nn < 0, 0, np.where(comp[nn.clip(0)] == main, 1, 2))
print('terrain tris', len(terr), 'walk', int((cat == 1).sum()), 'cut off', int((cat == 2).sum()), 'steep', int((cat == 0).sum()), '%.1fs' % (time.time() - t0), flush=True)
zl, zh = np.percentile(cen[:, 2], 2), np.percentile(cen[:, 2], 98); f = ((cen[:, 2] - zl) / (zh - zl)).clip(0, 1)[:, None]
lo, hi = np.array([0.08, 0.20, 0.06]), np.array([0.62, 0.55, 0.36])
col = np.where(cat[:, None] == 1, lo * (1 - f) + hi * f, np.where(cat[:, None] == 2, np.array([0.30, 0.26, 0.33]) * (0.7 + 0.6 * f), np.array([0.13, 0.12, 0.12]) * (0.8 + 0.6 * f)))
model = np.concatenate([d[k] for k in d.files if k.startswith('w_') or k.startswith('wi_')]).astype(np.float64)
mc = model.mean(1); model = model[(mc[:, 0] > X0) & (mc[:, 0] < X1) & (mc[:, 1] > Y0) & (mc[:, 1] < Y1)]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
def mesh(name, T, colors=None):
    V = np.stack([-T[..., 1], T[..., 0], T[..., 2]], -1).reshape(-1, 3).astype(np.float32); n = len(T)
    me = bpy.data.meshes.new(name); me.vertices.add(len(V)); me.vertices.foreach_set('co', V.ravel())
    me.loops.add(n * 3); me.loops.foreach_set('vertex_index', np.arange(n * 3, dtype=np.int32))
    me.polygons.add(n); me.polygons.foreach_set('loop_start', np.arange(0, n * 3, 3, dtype=np.int32)); me.update()
    if colors is not None:
        a = me.color_attributes.new('col', 'FLOAT_COLOR', 'FACE')
        a.data.foreach_set('color', np.concatenate([colors, np.ones((n, 1))], 1).astype(np.float32).ravel())
    ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); return ob, me
def mat(name, color=None, attr=False, back_clear=False, emit=0.0, height=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes['Principled BSDF']
    bs.inputs['Roughness'].default_value = 0.95
    if attr:
        at = nt.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'col'; nt.links.new(at.outputs['Color'], bs.inputs['Base Color'])
    elif height:
        geo = nt.nodes.new('ShaderNodeNewGeometry'); sp = nt.nodes.new('ShaderNodeSeparateXYZ'); mr = nt.nodes.new('ShaderNodeMapRange'); rp = nt.nodes.new('ShaderNodeValToRGB')
        mr.inputs['From Min'].default_value, mr.inputs['From Max'].default_value = height[0]
        nt.links.new(geo.outputs['Position'], sp.inputs[0]); nt.links.new(sp.outputs['Z'], mr.inputs['Value']); nt.links.new(mr.outputs['Result'], rp.inputs['Fac'])
        nt.links.new(rp.outputs['Color'], bs.inputs['Base Color']); rp.color_ramp.elements[0].color = height[1]; rp.color_ramp.elements[1].color = height[2]
    else:
        bs.inputs['Base Color'].default_value = color
    if emit:
        bs.inputs['Emission Color'].default_value = color; bs.inputs['Emission Strength'].default_value = emit
    if back_clear:
        geo = nt.nodes.new('ShaderNodeNewGeometry'); tr = nt.nodes.new('ShaderNodeBsdfTransparent'); mx = nt.nodes.new('ShaderNodeMixShader')
        nt.links.new(geo.outputs['Backfacing'], mx.inputs['Fac']); nt.links.new(bs.outputs[0], mx.inputs[1]); nt.links.new(tr.outputs[0], mx.inputs[2])
        nt.links.new(mx.outputs[0], nt.nodes['Material Output'].inputs['Surface'])
    return m
ob, me = mesh('terrain', terr, col); me.materials.append(mat('terrain', attr=True))
if len(model):
    ob, me = mesh('models', model); ob.visible_shadow = False   # caves would shade their own floors black from above
    me.materials.append(mat('models', back_clear=True, height=((float(np.percentile(model[..., 2], 2)), float(np.percentile(model[..., 2], 98))), (0.35, 0.16, 0.06, 1), (1.0, 0.72, 0.38, 1))))
if 'p_all' in d.files:
    pp = d['p_all'].astype(np.float64); pc = pp.mean(1); pp = pp[(pc[:, 0] > X0) & (pc[:, 0] < X1) & (pc[:, 1] > Y0) & (pc[:, 1] < Y1)]
    if len(pp):
        ob, me = mesh('props', pp); me.materials.append(mat('props', (0.55, 0.75, 0.95, 1)))
if liq:
    L = np.array(liq); q = []
    for xa, ya, xb, yb, h, bb in L:
        q.append([[xa, ya, h], [xa, yb, h], [xb, yb, h]]); q.append([[xb, yb, h], [xb, ya, h], [xa, ya, h]])
    q = np.array(q); bad = np.repeat(L[:, 5] > 0, 2)
    for nm_, sel, c_, e_ in (('water', ~bad, (0.10, 0.28, 0.55, 1), 0), ('lava', bad, (0.9, 0.22, 0.03, 1), 1.2)):
        if sel.any():
            ob, me = mesh(nm_, q[sel]); me.materials.append(mat(nm_, c_, emit=e_))
for ri, rf in enumerate(routes):
    R = np.load(rf); cd = bpy.data.curves.new('route%d' % ri, 'CURVE'); cd.dimensions = '3D'; cd.bevel_depth = 2.2 / PPY + 0.8
    sp = cd.splines.new('POLY'); sp.points.add(len(R) - 1)
    for k_, (x, y, z) in enumerate(R): sp.points[k_].co = (-y, x, z + 2.5, 1)
    ob = bpy.data.objects.new('route%d' % ri, cd); sc.collection.objects.link(ob); cd.materials.append(mat('r%d' % ri, (1, 0.85, 0.1, 1), emit=6))
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sun.data.energy = 3.0; sun.data.angle = math.radians(3)
sun.rotation_euler = (math.radians(40), 0, math.radians(135)); sc.collection.objects.link(sun)
wd = bpy.data.worlds.new('w'); sc.world = wd; wd.use_nodes = True; wd.node_tree.nodes['Background'].inputs[0].default_value = (0.35, 0.35, 0.38, 1)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); cam.data.type = 'ORTHO'
W, Hh = (Y1 - Y0), (X1 - X0); cam.data.ortho_scale = max(W, Hh)
cam.location = (-(Y0 + Y1) / 2, (X0 + X1) / 2, 3000); cam.data.clip_end = 8000; sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 16; sc.cycles.use_denoising = True
sc.cycles.transparent_max_bounces = 96; sc.cycles.max_bounces = 3
sc.render.resolution_x = int(W * PPY); sc.render.resolution_y = int(Hh * PPY); sc.render.filepath = OUT
sc.view_settings.view_transform = 'Standard'
bpy.ops.render.render(write_still=True)
print('rendered %s %dx%d %.1fs' % (OUT, sc.render.resolution_x, sc.render.resolution_y, time.time() - t0))
