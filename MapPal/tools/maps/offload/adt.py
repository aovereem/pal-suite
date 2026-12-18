import struct
def chunks(d):
    p = 0
    while p + 8 <= len(d):
        tag = d[p:p+4][::-1].decode('latin1'); sz = struct.unpack('<I', d[p+4:p+8])[0]
        yield tag, p + 8, sz
        p += 8 + sz
def maid(wdt):
    for tag, p, sz in chunks(wdt):
        if tag == 'MAID':
            v = struct.unpack('<%dI' % (sz // 4), wdt[p:p+sz])
            return [[v[(y * 64 + x) * 8] for x in range(64)] for y in range(64)]
def mcnks(adt):
    out = []
    for tag, p, sz in chunks(adt):
        if tag == 'MCNK':
            h = adt[p:p+128]
            flags, ix, iy = struct.unpack('<III', h[:12])
            holes = struct.unpack('<H', h[0x3C:0x3E])[0]
            if flags & 0x10000: holes = ('hr', h[0x14:0x1C])   # high-res holes: 8 rows x 8 bits, one per cell
            px, py, pz = struct.unpack('<fff', h[0x68:0x74])
            heights = None
            for t2, q, s2 in chunks(adt[p+128:p+sz]):
                if t2 == 'MCVT': heights = struct.unpack('<145f', adt[p+128+q:p+128+q+580])
            out.append((ix, iy, px, py, pz, holes, flags, heights))
    return out
