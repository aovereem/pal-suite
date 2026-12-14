# WMO reader for MapPal's indoor maps: collision triangles of every group, in WMO-local space.
import struct
from adt import chunks
def root_groups(c, fdid):
    r = c.read_fdid(fdid)
    n, gf = 0, []
    for tag, p, sz in chunks(r):
        if tag == 'MOHD': n = struct.unpack('<I', r[p + 4:p + 8])[0]
        elif tag == 'GFID': gf = list(struct.unpack('<%dI' % (sz // 4), r[p:p + sz]))
    return n, gf[:n] if gf else []
def group_tris(c, fdid):
    """Returns (verts [(x,y,z)], tris [(a,b,c,flags,material)])."""
    g = c.read_fdid(fdid)
    for tag, p, sz in chunks(g):
        if tag == 'MOGP':
            body = g[p + 0x44: p + sz]   # MOGP header is 0x44 bytes, then sub-chunks
            mopy = movi = movt = None
            for t2, q, s2 in chunks(body):
                if t2 == 'MOPY': mopy = body[q:q + s2]
                elif t2 == 'MOVI': movi = struct.unpack('<%dH' % (s2 // 2), body[q:q + s2])
                elif t2 == 'MOVT': movt = [struct.unpack('<3f', body[q + 12 * i: q + 12 * i + 12]) for i in range(s2 // 12)]
            if movi is None or movt is None: return [], []
            tris = []
            for i in range(len(movi) // 3):
                fl, mat = (mopy[2 * i], mopy[2 * i + 1]) if mopy else (0, 0)
                tris.append((movi[3 * i], movi[3 * i + 1], movi[3 * i + 2], fl, mat))
            return movt, tris
    return [], []
