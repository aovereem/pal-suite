# Minimal read-only CASC reader for a local WoW install (enough to pull map files by FileDataID).
# Usage as a module: c = Casc(data_dir, build_config_path); c.read_fdid(782779) -> bytes
import os, struct, zlib, glob

def blte(buf):
    assert buf[:4] == b'BLTE', 'not BLTE'
    hs = struct.unpack('>I', buf[4:8])[0]
    out = []
    if hs == 0:
        chunks = [(len(buf) - 8, None)]; pos = 8
    else:
        cnt = int.from_bytes(buf[9:12], 'big'); p = 12; chunks = []
        for _ in range(cnt):
            cs, ds = struct.unpack('>II', buf[p:p + 8]); chunks.append((cs, ds)); p += 24
        pos = hs
    for cs, ds in chunks:
        c = buf[pos:pos + cs]; pos += cs
        m = c[:1]
        if m == b'N': out.append(c[1:])
        elif m == b'Z': out.append(zlib.decompress(c[1:]))
        elif m == b'F': out.append(blte(c[1:]))
        elif m == b'E': raise ValueError('encrypted chunk')
        else: raise ValueError('mode %r' % m)
    return b''.join(out)

class Casc:
    def __init__(self, data_dir, build_config):
        self.dd = data_dir
        cfg = {}
        for line in open(build_config, encoding='utf-8', errors='replace'):
            if '=' in line:
                k, v = line.split('=', 1); cfg[k.strip()] = v.split()
        self.cfg = cfg
        self.idx = {}
        self._load_idx()
        enc_ekey = bytes.fromhex(cfg['encoding'][1])
        self.enc = blte(self._raw(enc_ekey))
        self._parse_encoding()
        root_ekey = self.ckey_to_ekey(bytes.fromhex(cfg['root'][0]))
        self.root = blte(self._raw(root_ekey))
        self._parse_root()

    def _load_idx(self):
        best = {}
        for f in glob.glob(os.path.join(self.dd, 'data', '*.idx')):
            n = os.path.basename(f)
            b, v = int(n[:2], 16), int(n[2:10], 16)
            if b not in best or v > best[b][0]: best[b] = (v, f)
        for b, (v, f) in best.items():
            d = open(f, 'rb').read()
            hhs = struct.unpack('<I', d[:4])[0]
            h = d[8:8 + hhs]
            ver, bucket, extra, szlen, offlen, keylen, offbits = struct.unpack('<HBBBBBB', h[:8])
            p = (8 + hhs + 15) & ~15
            esize = struct.unpack('<I', d[p:p + 4])[0]; p += 8
            rec = keylen + offlen + szlen
            for i in range(esize // rec):
                e = d[p + i * rec: p + (i + 1) * rec]
                k = e[:keylen]
                off = int.from_bytes(e[keylen:keylen + offlen], 'big')
                sz = int.from_bytes(e[keylen + offlen:], 'little')
                if k not in self.idx:
                    self.idx[k] = (off >> offbits, off & ((1 << offbits) - 1), sz)

    def _raw(self, ekey):
        a, off, sz = self.idx[ekey[:9]]
        with open(os.path.join(self.dd, 'data', 'data.%03d' % a), 'rb') as f:
            f.seek(off); d = f.read(sz)
        return d[30:]

    def _parse_encoding(self):
        e = self.enc
        assert e[:2] == b'EN'
        ver, ckl, ekl, cps, eps, cpc, epc, unk, esz = struct.unpack('>BBBHHIIBI', e[2:22])
        p = 22 + esz
        p += cpc * (ckl + 16)
        self.c2e = {}
        page = cps * 1024
        for i in range(cpc):
            q, end = p + i * page, p + (i + 1) * page
            while q < end:
                kc = e[q]
                if kc == 0: break
                ck = e[q + 6:q + 6 + ckl]
                self.c2e[ck] = e[q + 6 + ckl:q + 6 + ckl + ekl]
                q += 6 + ckl + ekl * kc

    def ckey_to_ekey(self, ck): return self.c2e[ck]

    def _parse_root(self):
        r = self.root
        self.fdid = {}
        p = 0; ver = 0; named = True
        if r[:4] == b'TSFM':
            hs, ver = struct.unpack('<II', r[4:12])
            if hs > 1000:  # old MFST without header size/version
                tot, named_n = hs, ver; hs, ver = 12, 0
            p = hs if ver else 12
        while p < len(r):
            n = struct.unpack('<I', r[p:p + 4])[0]
            if ver >= 2:
                loc, f1, f2, f3 = struct.unpack('<IIIB', r[p + 4:p + 17]); flags = f1 | f2 | (f3 << 17); p += 17
            else:
                flags, loc = struct.unpack('<II', r[p + 4:p + 12]); p += 12
            ids = struct.unpack('<%di' % n, r[p:p + 4 * n]); p += 4 * n
            cks = [r[p + 16 * i:p + 16 * (i + 1)] for i in range(n)]; p += 16 * n
            if not (flags & 0x10000000): p += 8 * n  # name hashes
            fid = -1
            english = (loc & 0x2) or loc == 0xFFFFFFFF or loc & 0x1f3f6 == 0
            for i in range(n):
                fid += ids[i] + 1
                if flags & 0x8000: continue  # low violence etc. skip? (0x80 = lowviolence)
                if fid not in self.fdid or english: self.fdid[fid] = cks[i]

    def read_fdid(self, fid):
        return blte(self._raw(self.ckey_to_ekey(self.fdid[fid])))
