# Builds MapPal's walkable route network for one continent from Forever's own map files.
# Usage: python3 build_nav.py <WoW Data dir> <build config> <wdt FileDataID> <instanceID> <out.lua> <step> [from] [count]
#   step "cells" (tiles from..from+count, saved to work/), "pieces" (same), then "encode" (writes out.lua).
#   Split in steps because the build machine stops anything running longer than ~3 minutes.
# Ground: ADT MCVT heights (cells ~4.17 yd). A cell is walkable if no slope in it is steeper than
# ~50 deg; deep water is swimmable (slower); lava/slime blocks. Per 33 yd map chunk, the walkable
# cells are split into connected pieces (a cliff can cut a chunk in two); each piece is a node, and
# nodes link to touching pieces in the 8 neighbouring chunks. Encoded per tile as 6-bit text.
import sys, os, struct, time, pickle
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from casc import Casc
from adt import chunks, maid

D, CFG, WDT, INST, OUT, STEP = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5], sys.argv[6]
FROM = int(sys.argv[7]) if len(sys.argv) > 7 else 0
COUNT = int(sys.argv[8]) if len(sys.argv) > 8 else 99999
WORK = os.path.join(os.path.dirname(os.path.abspath(OUT)), 'work%d' % INST)
os.makedirs(WORK, exist_ok=True)
TILE = 1600.0 / 3; CHUNK = TILE / 16; CELL = CHUNK / 8
MAXSLOPE = 1.2  # rise per yard (~50 degrees)
SWIM_DEPTH = 1.6
BAD_LIQUID = {3, 4, 7, 8, 11, 12, 15, 19, 20, 21}  # magma / slime style liquid types

c = Casc(D, CFG) if STEP in ('cells', 'heights') else None
tl = os.path.join(WORK, 'tiles.pkl')
if c and not os.path.exists(tl):
    pickle.dump(maid(c.read_fdid(WDT)), open(tl, 'wb'))
tiles = pickle.load(open(tl, 'rb'))
LIST = [(tx, ty) for ty in range(64) for tx in range(64) if tiles[ty][tx]]

def tile_cells(adt):
    """128x128 cell grid: 0 blocked, 1 walk, 2 swim. Row = south-going, col = east-going."""
    H = np.full((129, 129), np.nan, dtype=np.float32)   # outer vertices
    M = np.full((128, 128), np.nan, dtype=np.float32)   # inner (centre) vertices
    water = np.full((128, 128), np.nan, dtype=np.float32)
    bad = np.zeros((128, 128), dtype=bool)
    mh2o = None
    for tag, p, sz in chunks(adt):
        if tag == 'MH2O': mh2o = (p, sz)
        elif tag == 'MCNK':
            h = adt[p:p + 128]
            ix, iy = struct.unpack('<II', h[4:12])
            pz = struct.unpack('<f', h[0x70:0x74])[0]
            sub = adt[p + 128:p + sz]
            for t2, q, s2 in chunks(sub):
                if t2 == 'MCVT':
                    v = np.frombuffer(sub, dtype='<f4', count=145, offset=q) + pz
                    for r in range(9):
                        H[iy * 8 + r, ix * 8: ix * 8 + 9] = v[r * 17: r * 17 + 9]
                        if r < 8: M[iy * 8 + r, ix * 8: ix * 8 + 8] = v[r * 17 + 9: r * 17 + 17]
                    break
    if mh2o:
        base, sz = mh2o
        for ci in range(256):
            oi, lc, oa = struct.unpack('<III', adt[base + ci * 12: base + ci * 12 + 12])
            if not oi or not lc: continue
            cy, cx = divmod(ci, 16)
            for li in range(lc):
                q = base + oi + li * 24
                lt, lvf, mn, mx, xo, yo, w, hh, oex, ovd = struct.unpack('<HHffBBBBII', adt[q:q + 24])
                ex = None
                if oex:
                    nbytes = (w * hh + 7) // 8
                    ex = int.from_bytes(adt[base + oex: base + oex + nbytes], 'little')
                for yy in range(hh):
                    for xx in range(w):
                        if ex is not None and not (ex >> (yy * w + xx)) & 1: continue
                        r, col = cy * 8 + yo + yy, cx * 8 + xo + xx
                        if r < 128 and col < 128:
                            water[r, col] = mx if np.isnan(water[r, col]) else max(water[r, col], mx)
                            if lt in BAD_LIQUID: bad[r, col] = True
    a, b, cc, d = H[:-1, :-1], H[:-1, 1:], H[1:, :-1], H[1:, 1:]
    m = M
    edge = np.nanmax(np.stack([abs(a - b), abs(cc - d), abs(a - cc), abs(b - d)]), axis=0) / CELL
    half = CELL * 0.7071
    diag = np.nanmax(np.stack([abs(m - a), abs(m - b), abs(m - cc), abs(m - d)]), axis=0) / half
    slope = np.fmax(edge, diag)
    ground = np.nanmean(np.stack([a, b, cc, d]), axis=0)
    out = np.zeros((128, 128), dtype=np.uint8)
    ok = ~np.isnan(slope)
    out[ok & (slope <= MAXSLOPE)] = 1
    depth = water - ground
    swim = ~np.isnan(depth) & (depth > SWIM_DEPTH)
    out[swim] = 2
    out[~np.isnan(depth) & (depth > 0) & bad] = 0
    out[np.isnan(ground)] = 0
    hgt = ground
    return out, hgt

def components(cells):
    """Connected pieces (4-neighbour) of one 8x8 chunk; returns labels (0 = none) and piece list."""
    lab = [[0] * 8 for _ in range(8)]
    pieces = []
    for r in range(8):
        for col in range(8):
            if cells[r][col] and not lab[r][col]:
                n = len(pieces) + 1
                stack = [(r, col)]; lab[r][col] = n; members = []
                while stack:
                    y, x = stack.pop(); members.append((y, x))
                    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        yy, xx = y + dy, x + dx
                        if 0 <= yy < 8 and 0 <= xx < 8 and cells[yy][xx] and not lab[yy][xx]:
                            lab[yy][xx] = n; stack.append((yy, xx))
                pieces.append(members)
    return lab, pieces

DROP_MIN = 3.0      # yards: smaller steps are ordinary walking
FALL_MAX = 12.0     # yards of free fall allowed (about where fall damage starts to bite)
SLIDE = 2.5         # rise per yard steeper than this counts as falling, not sliding
def tile_drops(tx, ty, cells, hgt, labs):
    """One-way links from walkable ground down steep slopes / short drops you can't climb back up.
    Returns a set of ((gxA, gyA), pieceA, (gxB, gyB), pieceB)."""
    lab = np.zeros((128, 128), dtype=np.int16)
    for (gx, gy), l in labs.items():
        cx, cy = gx - tx * 16, gy - ty * 16
        lab[cy * 8: cy * 8 + 8, cx * 8: cx * 8 + 8] = np.array(l, dtype=np.int16)
    walk = (cells > 0) & (lab > 0)
    h = np.where(np.isnan(hgt), np.inf, hgt)
    out = set()
    R, C = np.indices((128, 128))
    for dr, dc in ((-1, 0), (-1, 1), (0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1)):
        step = CELL * (1.4142 if dr and dc else 1.0)
        mono = walk.copy(); ff = np.zeros((128, 128), dtype=np.float32); blocked = np.ones((128, 128), dtype=bool)
        prev = h.copy()
        for k in range(1, 7):
            rr, cc = R + dr * k, C + dc * k
            inside = (rr >= 0) & (rr < 128) & (cc >= 0) & (cc < 128)
            rr2, cc2 = np.clip(rr, 0, 127), np.clip(cc, 0, 127)
            cur = np.where(inside, h[rr2, cc2], np.inf)
            d = prev - cur
            mono &= inside & (d >= -0.3)
            ff += np.where(d / step > SLIDE, d, 0)
            wk = walk[rr2, cc2] & inside
            if k >= 2:
                cand = mono & blocked & wk & (ff <= FALL_MAX) & ((h - cur) >= DROP_MIN)
                for r, c0 in zip(*np.nonzero(cand)):
                    r2, c2 = r + dr * k, c0 + dc * k
                    a = (tx * 16 + c0 // 8, ty * 16 + r // 8); b = (tx * 16 + c2 // 8, ty * 16 + r2 // 8)
                    out.add((a, int(lab[r, c0]), b, int(lab[r2, c2])))
            blocked &= ~wk
            prev = cur
            if not mono.any(): break
    return out

t0 = time.time()
if STEP == 'cells':
    n = 0
    for (tx, ty) in LIST[FROM:FROM + COUNT]:
        f = os.path.join(WORK, 'c_%d_%d.npy' % (tx, ty))
        if os.path.exists(f): continue
        fid = tiles[ty][tx]
        try:
            np.save(f, tile_cells(c.read_fdid(fid))[0]); n += 1
        except Exception as ex:
            print('tile', tx, ty, 'skipped:', ex, file=sys.stderr)
    print('cells done', n, 'of', len(LIST), '%.0fs' % (time.time() - t0), file=sys.stderr)
    sys.exit(0)
if STEP == 'heights':
    n = 0
    for (tx, ty) in LIST[FROM:FROM + COUNT]:
        f = os.path.join(WORK, 'h_%d_%d.npy' % (tx, ty))
        if os.path.exists(f): continue
        try:
            np.save(f, tile_cells(c.read_fdid(tiles[ty][tx]))[1].astype(np.float16)); n += 1
        except Exception as ex:
            print('tile', tx, ty, 'skipped:', ex, file=sys.stderr)
    print('heights done', n, '%.0fs' % (time.time() - t0), file=sys.stderr)
    sys.exit(0)
if STEP == 'drops':
    for (tx, ty) in LIST[FROM:FROM + COUNT]:
        o = os.path.join(WORK, 'd_%d_%d.pkl' % (tx, ty))
        fc = os.path.join(WORK, 'c_%d_%d.npy' % (tx, ty)); fh = os.path.join(WORK, 'h_%d_%d.npy' % (tx, ty))
        fp = os.path.join(WORK, 'p_%d_%d.pkl' % (tx, ty))
        if os.path.exists(o) or not (os.path.exists(fc) and os.path.exists(fh) and os.path.exists(fp)): continue
        pickle.dump(tile_drops(tx, ty, np.load(fc), np.load(fh).astype(np.float32), pickle.load(open(fp, 'rb'))[1]), open(o, 'wb'))
    print('drops done', '%.0fs' % (time.time() - t0), file=sys.stderr)
    sys.exit(0)
if STEP == 'pieces':
    for (tx, ty) in LIST[FROM:FROM + COUNT]:
        f = os.path.join(WORK, 'c_%d_%d.npy' % (tx, ty)); o = os.path.join(WORK, 'p_%d_%d.pkl' % (tx, ty))
        if not os.path.exists(f) or os.path.exists(o): continue
        gl = np.load(f).tolist()
        tn, tl_ = {}, {}
        for cy in range(16):
            for cx in range(16):
                cells = [row[cx * 8: cx * 8 + 8] for row in gl[cy * 8: cy * 8 + 8]]
                lab, pieces = components(cells)
                order = sorted(range(len(pieces)), key=lambda i: -len(pieces[i]))
                keep = [i for i in order if len(pieces[i]) >= 2][:8]
                remap = {i + 1: k + 1 for k, i in enumerate(keep)}
                lab = [[remap.get(v, 0) for v in row] for row in lab]
                info = []
                for i in keep:
                    mem = pieces[i]
                    my = sum(y for y, _ in mem) / len(mem); mx = sum(x for _, x in mem) / len(mem)
                    best = min(mem, key=lambda m: (m[0] - my) ** 2 + (m[1] - mx) ** 2)
                    swim = sum(1 for y, x in mem if cells[y][x] == 2) * 2 > len(mem)
                    info.append((best[0] * 8 + best[1], swim))
                key = (tx * 16 + cx, ty * 16 + cy)
                if info:
                    tn[key] = info; tl_[key] = lab
        pickle.dump((tn, tl_), open(o, 'wb'))
    print('pieces done', '%.0fs' % (time.time() - t0), file=sys.stderr)
    sys.exit(0)

nodes, labels = {}, {}
grid = {}
for (tx, ty) in LIST:
    o = os.path.join(WORK, 'p_%d_%d.pkl' % (tx, ty))
    if os.path.exists(o):
        tn, tl_ = pickle.load(open(o, 'rb')); nodes.update(tn); labels.update(tl_); grid[(tx, ty)] = True
print('nodes', sum(len(v) for v in nodes.values()), 'chunks', len(nodes), '%.0fs' % (time.time() - t0), file=sys.stderr)

# edges: dir index 0..7 = N, NE, E, SE, S, SW, W, NW (gx east, gy south)
DIRS = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]
edges = {k: [set() for _ in v] for k, v in nodes.items()}
def link(ka, ia, d, kb, ib):
    edges[ka][ia - 1].add((d, ib)); edges[kb][ib - 1].add(((d + 4) % 8, ia))
def lab_at(gx, gy, r, col):
    l = labels.get((gx, gy)); return l[r][col] if l else 0
for (gx, gy), lab in labels.items():
    # east
    if (gx + 1, gy) in labels:
        o = labels[(gx + 1, gy)]
        for r in range(8):
            if lab[r][7] and o[r][0]: link((gx, gy), lab[r][7], 2, (gx + 1, gy), o[r][0])
    # south
    if (gx, gy + 1) in labels:
        o = labels[(gx, gy + 1)]
        for col in range(8):
            if lab[7][col] and o[0][col]: link((gx, gy), lab[7][col], 4, (gx, gy + 1), o[0][col])
    # south-east: corner cells, with both side cells open
    if (gx + 1, gy + 1) in labels and lab[7][7]:
        o = labels[(gx + 1, gy + 1)][0][0]
        if o and lab_at(gx + 1, gy, 7, 0) and lab_at(gx, gy + 1, 0, 7): link((gx, gy), lab[7][7], 3, (gx + 1, gy + 1), o)
    # south-west
    if (gx - 1, gy + 1) in labels and lab[7][0]:
        o = labels[(gx - 1, gy + 1)][0][7]
        if o and lab_at(gx - 1, gy, 7, 7) and lab_at(gx, gy + 1, 0, 0): link((gx, gy), lab[7][0], 5, (gx - 1, gy + 1), o)

# one-way drops (step "drops"): (dir 0..7 or 8 = same chunk, piece) per node
drops = {}
for (tx, ty) in LIST:
    o = os.path.join(WORK, 'd_%d_%d.pkl' % (tx, ty))
    if not os.path.exists(o): continue
    for a, ia, b, ib in pickle.load(open(o, 'rb')):
        if a not in nodes or b not in nodes or ia > len(nodes[a]) or ib > len(nodes[b]): continue
        dx, dy = b[0] - a[0], b[1] - a[1]
        if dx == 0 and dy == 0:
            if ia == ib: continue
            d = 8
        else:
            d = DIRS.index((dx, dy))
            if d < 8 and (d, ib) in edges[a][ia - 1]: continue
        drops.setdefault((a, ia), set()).add((d, ib))
print('drops', sum(len(v) for v in drops.values()), file=sys.stderr)

# lifts: (instance, name, x, y, z top, z bottom, seconds). Car positions from the world database.
LIFTS = [
    (1, 'Thunder Bluff lift', -1286.24, 189.72, 130.08, 68.59, 40),
    (1, 'Thunder Bluff lift', -1037.27, -49.24, 140.50, 69.02, 40),
    (1, 'Great Lift', -4665.43, -1827.67, 85.41, -44.14, 50),
    (1, 'Freewind Post lift', -5399.19, -2504.62, 89.02, -40.53, 50),
]
ORIGIN = 32 * TILE
def node_near(wx, wy, lo, hi, radius=60):
    best = None
    col0, row0 = (ORIGIN - wy) / CELL, (ORIGIN - wx) / CELL
    for row in range(int(row0) - 15, int(row0) + 16):
        for col in range(int(col0) - 15, int(col0) + 16):
            tx, ty = col // 128, row // 128
            fh = os.path.join(WORK, 'h_%d_%d.npy' % (tx, ty))
            if not os.path.exists(fh): continue
            gx, gy = col // 8, row // 8
            l = labels.get((gx, gy))
            if not l or not l[row % 8][col % 8]: continue
            hh = float(np.load(fh)[row % 128, col % 128])
            dist = ((row + 0.5 - row0) ** 2 + (col + 0.5 - col0) ** 2) ** 0.5 * CELL
            if not (lo <= hh <= hi) or dist > radius: continue
            if best is None or dist < best[0]: best = (dist, (gy * 1024 + gx) * 8 + l[row % 8][col % 8] - 1, hh)
    return best
links = []
for inst, name, x, y, zt, zb, secs in LIFTS:
    if inst != INST: continue
    mid = (zt + zb) / 2
    a, b = node_near(x, y, mid + 20, zt + 15), node_near(x, y, zb - 15, mid - 20)
    print('lift', name, a, b, file=sys.stderr)
    if a and b: links.append((a[1], b[1], secs, name))

# encode per tile: for each of 256 chunks: n, then per node: pos, flags(1=swim), degree, edges (dir*8 + piece-1)
A = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+/'
out = {}
for (tx, ty) in grid:
    s = []
    for cy in range(16):
        for cx in range(16):
            key = (tx * 16 + cx, ty * 16 + cy)
            info = nodes.get(key, [])
            s.append(A[len(info)])
            for i, (pos, swim) in enumerate(info):
                es = sorted(edges[key][i])
                dr = sorted(drops.get((key, i + 1), ()))[:20]
                s.append(A[pos]); s.append(A[(1 if swim else 0) + (2 if dr else 0)]); s.append(A[len(es)])
                for d, ib in es: s.append(A[d * 8 + ib - 1])
                if dr:
                    s.append(A[len(dr)])
                    for d, ib in dr: s.append(A[d]); s.append(A[ib - 1])
    out[ty * 64 + tx] = ''.join(s)
total = sum(len(v) for v in out.values())
with open(OUT, 'w', encoding='ascii', newline='\n') as f:
    f.write('-- Generated by MapPal tools/terrain/build_nav.py from Forever\'s map files. Do not edit.\n')
    f.write('-- Walkable route network, instance %d: per map tile (row*64+col), 256 chunks of 6-bit text.\n' % INST)
    f.write('local _, ns = ...\nns.nav = ns.nav or {}\nns.nav[%d] = {\n' % INST)
    for k in sorted(out): f.write('[%d]="%s",\n' % (k, out[k]))
    f.write('}\n')
    f.write('ns.navLinks = ns.navLinks or {}\nns.navLinks[%d] = {\n' % INST)
    for a, b, secs, name in links: f.write('{ a = %d, b = %d, secs = %d, name = "%s" },\n' % (a, b, secs, name))
    f.write('}\n')
print('wrote', OUT, 'bytes', total, '%.0fs' % (time.time() - t0), file=sys.stderr)
