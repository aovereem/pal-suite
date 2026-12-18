# Terrain triangles and liquid for plan.py: ADT tiles of a dungeon's WDT inside a world box.
import struct, numpy as np
from adt import chunks, mcnks
UNIT = 533.3333 / 128
def tiles_in(c, wdt_fdid, box):
    b = c.read_fdid(wdt_fdid); out = []
    xmin, xmax, ymin, ymax = box
    for tag, p, sz in chunks(b):
        if tag == 'MAID':
            for k in range(4096):
                v = struct.unpack_from('<8I', b, p + k * 32)
                if not v[0]: continue
                tx, ty = k % 64, k // 64
                # tile covers world x (32-ty)*533 .. -533, y (32-tx)*533 .. -533
                tx0 = (32 - ty) * 533.3333; ty0 = (32 - tx) * 533.3333
                if tx0 < xmin or tx0 - 533.34 > xmax or ty0 < ymin or ty0 - 533.34 > ymax: continue
                out.append(v[0])
    return out
def terrain(c, wdt_fdid, box):
    tris = []; liq = []
    for fid in tiles_in(c, wdt_fdid, box):
        a = c.read_fdid(fid)
        for ix, iy, px, py, pz, holes, flags, h in mcnks(a):
            if h is None: continue
            if px < box[0] - 40 or px - 33.4 > box[1] or py < box[2] - 40 or py - 33.4 > box[3]: continue
            for r in range(8):
                for cc in range(8):
                    if isinstance(holes, tuple):
                        if (holes[1][r] >> cc) & 1: continue
                    elif holes and (holes >> ((r // 2) * 4 + cc // 2)) & 1: continue
                    def V(rr, c2, inner=False):
                        if inner: return (px - (rr + .5) * UNIT, py - (c2 + .5) * UNIT, pz + h[rr * 17 + 9 + c2])
                        return (px - rr * UNIT, py - c2 * UNIT, pz + h[rr * 17 + c2])
                    a_, b_, c_, d_, m_ = V(r, cc), V(r, cc + 1), V(r + 1, cc + 1), V(r + 1, cc), V(r, cc, True)
                    tris += [(a_, b_, m_), (b_, c_, m_), (c_, d_, m_), (d_, a_, m_)]
        # MH2O liquid: one surface height per instance rectangle (chunk cells)
        for tag, p, sz in chunks(a):
            if tag != 'MH2O': continue
            base = p
            mc = mcnks(a)
            for k in range(256):
                oi, lc, oa = struct.unpack_from('<3I', a, base + k * 12)
                if not lc: continue
                ix, iy, px, py, pz = mc[k][:5]
                for L in range(lc):
                    t, lvf, hmin, hmax, xo, yo, w, hh, ob, ov = struct.unpack_from('<HHffBBBBII', a, base + oi + L * 24)
                    kind = 2 if t in (3, 19) else 3 if t in (4, 20) else 0
                    for yy in range(yo, yo + hh):
                        for xx in range(xo, xo + w):
                            liq.append((px - (yy + .5) * UNIT, py - (xx + .5) * UNIT, hmax, kind))
    T = np.array(tris, dtype=np.float32).reshape(-1, 3, 3)
    # Forever's new maps have filler chunks with wild heights (edges of 1000+ yd): no real ground is that steep
    if len(T):
        e = np.max(np.stack([np.linalg.norm(T[:, 1] - T[:, 0], axis=1), np.linalg.norm(T[:, 2] - T[:, 0], axis=1), np.linalg.norm(T[:, 2] - T[:, 1], axis=1)]), axis=0)
        T = T[e < 60]
    return T, liq
