# rooms.py D C KEY fdid cx cy cz yaw -> rooms_KEY.json: per WMO group: index, descriptive name, floor area, floor centroid + floor sample points (world)
import sys, struct, os, json, math
sys.path.insert(0, os.path.expanduser('~/terrain'))
from casc import Casc
import wmo
D, C, K = sys.argv[1:4]; fd = int(sys.argv[4]); CX, CY, CZ, YAW = map(float, sys.argv[5:9])
c = Casc(D, C)
th = math.radians(YAW + 180); ct, st = math.cos(th), math.sin(th)
r = c.read_fdid(fd); names = b''
for tag, p, sz in wmo.chunks(r):
    if tag == 'MOGN': names = r[p:p+sz]
n, gf = wmo.root_groups(c, fd)
def nm(o): return names[o:names.index(b'\0', o)].decode('latin1') if 0 <= o < len(names) else ''
out = []
for k, g in enumerate(gf):
    try: gb = c.read_fdid(g)
    except Exception: continue
    n1 = n2 = 0
    for tag, p, sz in wmo.chunks(gb):
        if tag == 'MOGP': n1, n2 = struct.unpack_from('<2I', gb, p); break
    v, t = wmo.group_tris(c, g)
    pts = []; area = 0.0
    for a, b, cc, fl, mat in t:
        if fl & 0x04 and not fl & 0x08: pass
        A, B, Cc = v[a], v[b], v[cc]
        ux, uy, uz = B[0]-A[0], B[1]-A[1], B[2]-A[2]; vx, vy, vz = Cc[0]-A[0], Cc[1]-A[1], Cc[2]-A[2]
        nx, ny, nz = uy*vz-uz*vy, uz*vx-ux*vz, ux*vy-uy*vx; l = math.sqrt(nx*nx+ny*ny+nz*nz)
        if l == 0 or abs(nz)/l < 0.64: continue
        ar = l/2; lx, ly, lz = (A[0]+B[0]+Cc[0])/3, (A[1]+B[1]+Cc[1])/3, (A[2]+B[2]+Cc[2])/3
        pts.append((CX + lx*ct - ly*st, CY + lx*st + ly*ct, CZ + lz, ar)); area += ar
    if not pts: continue
    sx = sum(p[0]*p[3] for p in pts)/area; sy = sum(p[1]*p[3] for p in pts)/area; sz_ = sum(p[2]*p[3] for p in pts)/area
    step = max(1, len(pts)//400)
    out.append(dict(k=k, name=nm(n1), desc=nm(n2), area=round(area,1), c=[round(sx,1), round(sy,1), round(sz_,1)], pts=[[round(p[0],1), round(p[1],1), round(p[2],1), round(p[3],1)] for p in pts[::step]]))
json.dump(out, open(os.path.expanduser('~/fv/rooms/rooms_%s.json' % K), 'w'))
print(K, len(out), 'groups', len(set(o['desc'] for o in out if o['desc'])), 'names')
