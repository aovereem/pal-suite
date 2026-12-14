import numpy as np, struct, os
KEYS = {}
def load_keys(path):
    for line in open(path):
        p = line.split()
        if len(p) >= 2 and len(p[0]) == 16 and len(p[1]) == 32:
            try: KEYS[int(p[0], 16)] = bytes.fromhex(p[1])
            except ValueError: pass
def _rotl(v, n): return (v << np.uint32(n)) | (v >> np.uint32(32 - n))
def salsa20(key, nonce, data):
    # 16-byte key (tau), 8-byte nonce, numpy over all 64-byte blocks
    n = (len(data) + 63) // 64
    k = struct.unpack('<4I', key); nn = struct.unpack('<2I', nonce)
    t = struct.unpack('<4I', b'expand 16-byte k')
    ctr = np.arange(n, dtype=np.uint64)
    st = np.zeros((16, n), dtype=np.uint32)
    st[0], st[5], st[10], st[15] = t
    st[1], st[2], st[3], st[4] = k
    st[11], st[12], st[13], st[14] = k
    st[6], st[7] = nn
    st[8] = (ctr & 0xffffffff).astype(np.uint32); st[9] = (ctr >> np.uint64(32)).astype(np.uint32)
    x = st.copy()
    def qr(a, b, c, d):
        x[b] ^= _rotl(x[a] + x[d], 7); x[c] ^= _rotl(x[b] + x[a], 9)
        x[d] ^= _rotl(x[c] + x[b], 13); x[a] ^= _rotl(x[d] + x[c], 18)
    with np.errstate(over='ignore'):
        for _ in range(10):
            qr(0, 4, 8, 12); qr(5, 9, 13, 1); qr(10, 14, 2, 6); qr(15, 3, 7, 11)
            qr(0, 1, 2, 3); qr(5, 6, 7, 4); qr(10, 11, 8, 9); qr(15, 12, 13, 14)
        x += st
    ks = x.T.astype('<u4').tobytes()[:len(data)]
    return (np.frombuffer(data, np.uint8) ^ np.frombuffer(ks, np.uint8)).tobytes()
def decrypt_chunk(c, index):
    # c starts after the 'E'
    kl = c[0]; name = int.from_bytes(c[1:1 + kl], 'little'); p = 1 + kl
    il = c[p]; iv = bytearray(c[p + 1:p + 1 + il]); p += 1 + il
    typ = c[p:p + 1]; p += 1
    key = KEYS.get(name)
    if key is None: raise ValueError('encrypted chunk, no key %016X' % name)
    for i in range(4): iv[i] ^= (index >> (8 * i)) & 0xff
    if typ != b'S': raise ValueError('cipher %r' % typ)
    return salsa20(key, bytes(iv) + b'\0' * (8 - len(iv)), c[p:])
