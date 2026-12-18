# Lists every building/cave model (WMO) placed on a continent, from the ADT _obj0 files.
# Usage: python3 wmo_places.py <Data> <buildcfg> <wdt FDID> <out.pkl>
# out: {uniqueId: (fdid or name, wx, wy, wz, rx, ry, rz, (minx,miny,minz,maxx,maxy,maxz) world-ish ADT coords, flags, scale)}
import sys, os, struct, pickle
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from casc import Casc
from adt import chunks
D, CFG, WDT, OUT = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
c = Casc(D, CFG)
w = c.read_fdid(WDT)
ORIGIN = 32 * 1600.0 / 3
maid = None
for tag, p, sz in chunks(w):
    if tag == 'MAID': maid = struct.unpack('<%dI' % (sz // 4), w[p:p + sz])
out = {}
for t in range(4096):
    obj = maid[t * 8 + 1]
    if not obj: continue
    try: d = c.read_fdid(obj)
    except Exception as ex:
        print('tile', t, ex, file=sys.stderr); continue
    names = []
    for tag, p, sz in chunks(d):
        if tag == 'MWMO': names = d[p:p + sz]
        if tag == 'MODF':
            for i in range(sz // 64):
                e = d[p + i * 64: p + i * 64 + 64]
                nid, uid = struct.unpack('<II', e[:8])
                px, py, pz, rx, ry, rz = struct.unpack('<6f', e[8:32])
                ext = struct.unpack('<6f', e[32:56])
                fl, ds, ns_, sc = struct.unpack('<HHHH', e[56:64])
                ref = nid if fl & 0x8 else ('name@%d' % nid)
                out[uid] = (ref, ORIGIN - pz, ORIGIN - px, py, rx, ry, rz, ext, fl, sc, t % 64, t // 64)
pickle.dump(out, open(OUT, 'wb'))
print('placements', len(out), 'models', len(set(v[0] for v in out.values())), file=sys.stderr)
