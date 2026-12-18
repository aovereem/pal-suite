# Export one area's game geometry for the Blender walkable-path pass (runs on the PC, next to tools/terrain).
# Terrain (with holes, the cut-outs where cave mouths are) + every placed WMO (cave/tunnel/building model)
# whose box touches the area, already moved into world coordinates.
# Usage: python3 export_area.py <Data> <buildcfg> <wdtFDID> <places.pkl> <workdir> xmin xmax ymin ymax <out.npz>
import sys, os, struct, pickle
import numpy as np
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'terrain')
sys.path.insert(0, T)
a = sys.argv[1:]
sys.argv = [sys.argv[0], a[0], a[1], a[2], '0', a[3], 'none', a[4], 'none']
src = open(os.path.join(T, 'build_passages.py')).read().split("if STEP == 'scan':")[0]
exec(src)
X0, X1, Y0, Y1 = map(float, a[5:9]); OUT = a[9]
P = pickle.load(open(PL, 'rb'))

def tile_full(tx, ty):
    if not (0 <= tx < 64 and 0 <= ty < 64): return None
    fid = maid()[(ty * 64 + tx) * 8]
    if not fid: return None
    adt = casc().read_fdid(fid)
    H = np.full((129, 129), np.nan, np.float32); M = np.full((128, 128), np.nan, np.float32)
    hole = np.zeros((128, 128), bool)
    for tag, p, sz in chunks(adt):
        if tag != 'MCNK': continue
        h = adt[p:p + 128]
        flags, ix, iy = struct.unpack('<III', h[0:12])
        pz = struct.unpack('<f', h[0x70:0x74])[0]
        if flags & 0x10000:           # high-res holes: 8 bytes, 1 bit per cell
            hb = h[0x14:0x1C]
            for r in range(8):
                for cc in range(8):
                    if (hb[r] >> cc) & 1: hole[iy * 8 + r, ix * 8 + cc] = True
        else:
            lo = struct.unpack('<H', h[0x3C:0x3E])[0]
            for b in range(16):
                if (lo >> b) & 1:
                    r, cc = divmod(b, 4)
                    hole[iy * 8 + r * 2: iy * 8 + r * 2 + 2, ix * 8 + cc * 2: ix * 8 + cc * 2 + 2] = True
        sub = adt[p + 128:p + sz]
        for t2, q, s2 in chunks(sub):
            if t2 == 'MCVT':
                v = np.frombuffer(sub, dtype='<f4', count=145, offset=q) + pz
                for r in range(9):
                    H[iy * 8 + r, ix * 8: ix * 8 + 9] = v[r * 17: r * 17 + 9]
                    if r < 8: M[iy * 8 + r, ix * 8: ix * 8 + 8] = v[r * 17 + 9: r * 17 + 17]
                break
    cells, ground = tile_cells(adt)   # 0 blocked, 1 walk, 2 swim (same rules as the shipped map)
    # liquid surface per cell: height, and 1 = lava/slime (never walk), 0 = water
    lh = np.full((128, 128), np.nan, np.float32); lk = np.zeros((128, 128), np.uint8)
    for tag, p, sz in chunks(adt):
        if tag != 'MH2O': continue
        base = p
        for ci in range(256):
            oi, lc, oa = struct.unpack('<III', adt[base + ci * 12: base + ci * 12 + 12])
            if not oi or not lc: continue
            cy, cx = divmod(ci, 16)
            for li in range(lc):
                q = base + oi + li * 24
                lt, lvf, mn, mx, xo, yo, w, hh, oex, ovd = struct.unpack('<HHffBBBBII', adt[q:q + 24])
                ex = int.from_bytes(adt[base + oex: base + oex + (w * hh + 7) // 8], 'little') if oex else None
                for yy in range(hh):
                    for xx in range(w):
                        if ex is not None and not (ex >> (yy * w + xx)) & 1: continue
                        r, col = cy * 8 + yo + yy, cx * 8 + xo + xx
                        if r < 128 and col < 128:
                            lh[r, col] = mx if np.isnan(lh[r, col]) else max(lh[r, col], mx)
                            if lt in BAD_LIQUID: lk[r, col] = 1
    return H, M, hole, cells, lh, lk
tiles = {}
for tx in range(int((ORIGIN - Y1) // TILE), int((ORIGIN - Y0) // TILE) + 1):
    for ty in range(int((ORIGIN - X1) // TILE), int((ORIGIN - X0) // TILE) + 1):
        r = tile_full(tx, ty)
        if r: tiles['%d_%d' % (tx, ty)] = r
out = {}
for k, (H, M, hole, cells, lh, lk) in tiles.items():
    out['tH_' + k] = H; out['tM_' + k] = M; out['tHole_' + k] = hole; out['tCell_' + k] = cells
    out['tLiqH_' + k] = lh; out['tLiqBad_' + k] = lk

def model_liquid(fd):
    # WMO liquid (MLIQ) as local points (x, y, height, bad) one per 4.17-yd liquid tile
    r = casc().read_fdid(fd); n, gf = wmo.root_groups(casc(), fd); typed = False
    for t_, p_, s_ in chunks(r):
        if t_ == 'MOHD' and struct.unpack_from('<H', r, p_ + 60)[0] & 4: typed = True
    U = 533.3333 / 128; pts = []
    for f in gf:
        try: g = casc().read_fdid(f)
        except Exception: continue
        for tag, p, sz in chunks(g):
            if tag != 'MOGP': continue
            gl = struct.unpack_from('<I', g, p + 0x34)[0]
            body = g[p + 0x44:p + sz]
            for t2, q, s2 in chunks(body):
                if t2 != 'MLIQ': continue
                xv, yv, xt, yt = struct.unpack_from('<4i', body, q); lx0, ly0, lz0 = struct.unpack_from('<3f', body, q + 16)
                hs = struct.unpack_from('<' + 'f' * (2 * xv * yv), body, q + 30)[1::2]
                tl = body[q + 30 + 8 * xv * yv: q + 30 + 8 * xv * yv + xt * yt]
                for ty_ in range(yt):
                    for tx_ in range(xt):
                        f_ = tl[ty_ * xt + tx_]
                        if (f_ & 0x0F) == 0x0F: continue
                        h = max(hs[ty_ * xv + tx_], hs[ty_ * xv + tx_ + 1], hs[(ty_ + 1) * xv + tx_], hs[(ty_ + 1) * xv + tx_ + 1])
                        if typed: bad = gl in (15, 19, 20, 21) or (1 <= gl <= 12 and (gl - 1) % 4 in (2, 3))
                        else: bad = (f_ & 0x0F) in (2, 3, 6, 7)
                        pts.append((lx0 + (tx_ + .5) * U, ly0 + (ty_ + .5) * U, h, 1.0 if bad else 0.0))
    return np.array(pts, np.float64).reshape(-1, 4)
SPLIT = {}
def model_split(fd):
    # collision triangles (same filter as model_tris) split by the group's interior flag (MOGP flags 0x2000):
    # interior groups = caves, tunnels, inside buildings (the game says "indoors"); the rest = outdoor parts (city streets, bridges)
    if fd in SPLIT: return SPLIT[fd]
    n, gf = wmo.root_groups(casc(), fd); I, X = [], []
    for f in gf:
        try: g = casc().read_fdid(f)
        except Exception: continue
        gflags = 0
        for tag, p, sz in chunks(g):
            if tag == 'MOGP': gflags = struct.unpack_from('<I', g, p + 8)[0]
        try: v, t = wmo.group_tris(casc(), f)
        except Exception: continue
        if not t: continue
        V = np.array(v, dtype=np.float64)
        T_ = np.array([(a, b, cc) for a, b, cc, fl, mat in t if not fl or (fl & 0x08) or ((fl & 0x20) and not (fl & 0x04))])
        if not len(T_): continue
        (I if gflags & 0x2000 else X).append(V[T_])
    SPLIT[fd] = (np.concatenate(I) if I else np.zeros((0, 3, 3)), np.concatenate(X) if X else np.zeros((0, 3, 3)))
    return SPLIT[fd]
wm = []
for uid, v in P.items():
    ref, wx, wy, wz, rx, ry, rz, ext, fl, sc = v[:10]
    if not isinstance(ref, int): continue
    if not (X0 - 300 < wx < X1 + 300 and Y0 - 300 < wy < Y1 + 300): continue
    F0, W0 = model_tris(ref)
    if not len(F0) and not len(W0): continue
    Tm = best_tilt(F0, wx, wy, wz, rx, ry, rz, sc) if (abs(rx) > 0.5 or abs(rz) > 0.5) and len(F0) else None
    Ii, Xo = model_split(ref)
    parts = [place(x, wx, wy, wz, ry, sc, Tm) for x in (Ii, Xo) if len(x)]
    if not parts: continue
    tr = np.concatenate(parts).astype(np.float32)
    mn, mx = tr.reshape(-1, 3).min(0), tr.reshape(-1, 3).max(0)
    if mx[0] < X0 or mn[0] > X1 or mx[1] < Y0 or mn[1] > Y1: continue
    if len(Xo): out['w_%d_%d' % (uid, ref)] = place(Xo, wx, wy, wz, ry, sc, Tm).astype(np.float32)
    if len(Ii): out['wi_%d_%d' % (uid, ref)] = place(Ii, wx, wy, wz, ry, sc, Tm).astype(np.float32)
    wm.append((uid, ref, len(Ii), len(Xo)))
    L = model_liquid(ref)
    if len(L):
        q = place(L[:, :3].reshape(-1, 1, 3), wx, wy, wz, ry, sc, Tm).reshape(-1, 3)
        out['l_%d' % uid] = np.concatenate([q, L[:, 3:]], 1).astype(np.float32)

# ---------- props (M2 doodads: rocks, trees, fences, crates) with collision triangles ----------
M2C = {}
def m2_coll(fd):
    if fd in M2C: return M2C[fd]
    r = None
    try:
        b = casc().read_fdid(fd); o = 8 if b[:4] == b'MD21' else 0
        if b[o:o + 4] == b'MD20':
            ni, oi = struct.unpack_from('<II', b, o + 0xD8); nv, ov = struct.unpack_from('<II', b, o + 0xE0)
            if ni >= 3 and nv:
                I = np.frombuffer(b, '<u2', ni - ni % 3, o + oi).reshape(-1, 3); V = np.frombuffer(b, '<f4', nv * 3, o + ov).reshape(-1, 3)
                if I.max() < nv: r = V[I].astype(np.float64)
    except Exception: r = None
    M2C[fd] = r; return r
TILT_PICK = {}
props = []; nprops = 0
for k in tiles:
    tx, ty = map(int, k.split('_'))
    fid = maid()[(ty * 64 + tx) * 8 + 1]
    if not fid: continue
    ob = casc().read_fdid(fid)
    for tag, p, sz in chunks(ob):
        if tag != 'MDDF': continue
        for i in range(sz // 36):
            e = ob[p + i * 36: p + i * 36 + 36]
            nid, uid = struct.unpack('<II', e[:8]); px, py, pz, rx, ry, rz = struct.unpack('<6f', e[8:32]); sc_, fl = struct.unpack('<HH', e[32:36])
            if not fl & 0x40: continue
            wx, wy, wz = ORIGIN - pz, ORIGIN - px, py
            if not (X0 - 20 < wx < X1 + 20 and Y0 - 20 < wy < Y1 + 20): continue
            m = m2_coll(nid)
            if m is None: continue
            Tm = None
            if abs(rx) > 0.5 or abs(rz) > 0.5:
                Tm = tilt_matrix(TILTS[int(os.environ.get('PROP_TILT', '0'))], rx, rz)
            props.append(place(m, wx, wy, wz, ry, sc_, Tm)); nprops += 1
if props: out['p_all'] = np.concatenate(props).astype(np.float32)
np.savez_compressed(OUT, **out)
print('props', nprops, 'prop tris', sum(len(x) for x in props), 'm2 models', len(M2C), 'with collision', sum(v is not None for v in M2C.values()), file=sys.stderr)
print('tiles', list(tiles), 'models', wm, file=sys.stderr)
