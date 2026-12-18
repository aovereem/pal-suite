# Pilot picture: Blender (Cycles, CPU, headless) top-down cutaway of an area with the walk graph's route.
# Terrain lying over a model's floors is cut away so tunnels/caves show; model walls seen from behind are see-through.
# Usage: python3 render.py <area.npz> <walk.npz> <route.npy|-> <out.png> [px_per_yd]
import sys, math
import numpy as np
import bpy
src, walk, route, OUT = sys.argv[1:5]; PPY = float(sys.argv[5]) if len(sys.argv) > 5 else 1.6
TILE = 1600.0 / 3; TCELL = TILE / 128; ORIGIN = 32 * TILE
d = np.load(src); w = np.load(walk); X0, X1, Y0, Y1, C = w['area']; N = w['nodes']
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
def B(x, y, z): return np.stack([-y, x, z], -1)
# columns that have a model floor: terrain above them (by > 3 yd) is cut away
mf = N[N[:, 3] == 1]; floor_top = {}
for i, j, z, m in mf: floor_top[(int(i) // 4, int(j) // 4)] = max(z, floor_top.get((int(i) // 4, int(j) // 4), -1e9))
terr = []
for k in d.files:
    if not k.startswith('tH_'): continue
    tx, ty = map(int, k[3:].split('_')); H, M, hole = d['tH_' + k[3:]], d['tM_' + k[3:]], d['tHole_' + k[3:]]
    r, c = np.mgrid[0:128, 0:128]
    xa, xb = ORIGIN - ty * TILE - r * TCELL, ORIGIN - ty * TILE - (r + 1) * TCELL
    ya, yb = ORIGIN - tx * TILE - c * TCELL, ORIGIN - tx * TILE - (c + 1) * TCELL
    xm, ym = (xa + xb) / 2, (ya + yb) / 2
    keep = ~hole & ~np.isnan(M) & (xm > X0 - 5) & (xm < X1 + 5) & (ym > Y0 - 5) & (ym < Y1 + 5)
    A = np.stack([xa, ya, H[:-1, :-1]], -1); Bq = np.stack([xa, yb, H[:-1, 1:]], -1)
    Cq = np.stack([xb, yb, H[1:, 1:]], -1); D_ = np.stack([xb, ya, H[1:, :-1]], -1); Mm = np.stack([xm, ym, M], -1)
    for p, q in ((A, Bq), (Bq, Cq), (Cq, D_), (D_, A)):
        terr.append(np.stack([p[keep], q[keep], Mm[keep]], 1))
terr = np.concatenate(terr)
cen = terr.mean(1); cut = np.zeros(len(terr), bool)
for n_, (x, y, z) in enumerate(cen):
    key = (int((x - X0) / C) // 4, int((y - Y0) / C) // 4)
    ft = max([floor_top.get((key[0] + a, key[1] + b), -1e9) for a in (-1, 0, 1) for b in (-1, 0, 1)])
    if z > ft + 3 and ft > -1e8: cut[n_] = True
terr = terr[~cut]
model = np.concatenate([d[k] for k in d.files if k.startswith('w_')]).astype(np.float64)
mc = model.mean(1); model = model[(mc[:, 0] > X0 - 20) & (mc[:, 0] < X1 + 20) & (mc[:, 1] > Y0 - 20) & (mc[:, 1] < Y1 + 20)]
def add_mesh(name, T, mat):
    V = B(T[..., 0], T[..., 1], T[..., 2]).reshape(-1, 3); n = len(T)
    me = bpy.data.meshes.new(name)
    me.from_pydata(V.tolist(), [], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(n)]); me.update()
    ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); me.materials.append(mat); return ob
def material(name, base, back_clear=False, by_height=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes['Principled BSDF']
    bs.inputs['Roughness'].default_value = 0.9
    if by_height:
        # colour by height: geometry position z -> colour ramp
        geo = nt.nodes.new('ShaderNodeNewGeometry'); sep = nt.nodes.new('ShaderNodeSeparateXYZ')
        mr = nt.nodes.new('ShaderNodeMapRange'); ramp = nt.nodes.new('ShaderNodeValToRGB')
        mr.inputs['From Min'].default_value, mr.inputs['From Max'].default_value = by_height
        nt.links.new(geo.outputs['Position'], sep.inputs[0]); nt.links.new(sep.outputs['Z'], mr.inputs['Value'])
        nt.links.new(mr.outputs['Result'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], bs.inputs['Base Color'])
        ramp.color_ramp.elements[0].color = base[0]; ramp.color_ramp.elements[1].color = base[1]
    else:
        bs.inputs['Base Color'].default_value = base
    if back_clear:
        geo = nt.nodes.new('ShaderNodeNewGeometry'); tr = nt.nodes.new('ShaderNodeBsdfTransparent'); mix = nt.nodes.new('ShaderNodeMixShader')
        out = nt.nodes['Material Output']
        nt.links.new(geo.outputs['Backfacing'], mix.inputs['Fac']); nt.links.new(bs.outputs[0], mix.inputs[1]); nt.links.new(tr.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs['Surface'])
    return m
zlo, zhi = float(np.nanmin(terr[..., 2])), float(np.nanmax(terr[..., 2]))
add_mesh('terrain', terr, material('terrain', ((0.10, 0.16, 0.07, 1), (0.55, 0.58, 0.50, 1)), by_height=(zlo, zhi)))
add_mesh('model', model, material('model', ((0.35, 0.20, 0.10, 1), (0.95, 0.70, 0.40, 1)), back_clear=True, by_height=(float(model[..., 2].min()), float(model[..., 2].max()))))
if route != '-':
    R = np.load(route)
    cd = bpy.data.curves.new('route', 'CURVE'); cd.dimensions = '3D'; cd.bevel_depth = 1.0
    sp = cd.splines.new('POLY'); sp.points.add(len(R) - 1)
    for k_, (x, y, z) in enumerate(R): sp.points[k_].co = (-y, x, z + 1.5, 1)
    ob = bpy.data.objects.new('route', cd); sc.collection.objects.link(ob)
    m = bpy.data.materials.new('route'); m.use_nodes = True; bs = m.node_tree.nodes['Principled BSDF']
    bs.inputs['Base Color'].default_value = (1, 0.85, 0.1, 1); bs.inputs['Emission Color'].default_value = (1, 0.8, 0.1, 1); bs.inputs['Emission Strength'].default_value = 3
    cd.materials.append(m)
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sun.data.energy = 3.5
sun.rotation_euler = (math.radians(35), 0, math.radians(135)); sc.collection.objects.link(sun)
wd = bpy.data.worlds.new('w'); sc.world = wd; wd.use_nodes = True; wd.node_tree.nodes['Background'].inputs[0].default_value = (0.25, 0.25, 0.28, 1)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); cam.data.type = 'ORTHO'
W, Hh = (Y1 - Y0), (X1 - X0)
cam.data.ortho_scale = max(W, Hh); cam.location = (-(Y0 + Y1) / 2, (X0 + X1) / 2, 2000); cam.data.clip_end = 5000
sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = True
sc.render.resolution_x = int(W * PPY); sc.render.resolution_y = int(Hh * PPY); sc.render.filepath = OUT
sc.cycles.transparent_max_bounces = 16
bpy.ops.render.render(write_still=True)
print('rendered', OUT)
