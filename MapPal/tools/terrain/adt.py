# ADT/WDT chunk helpers for build_nav.py.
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
