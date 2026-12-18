# Tunnels, caves and other walk-through models (WMOs) on a continent, as shortcuts for MapPal's
# walkable map. The ground map (build_nav.py) only knows terrain, so a tunnel through a cliff
# looks like solid rock. For every placed WMO: rasterise its floors (1.5 yd columns, head room,
# small steps), find where a floor meets walkable ground (doors), and when walking through the
# model is clearly shorter than the best way over ground, add a two-way link between the two
# ground nodes, with the way through as points.
# Usage: python3 build_passages.py <Data> <buildcfg> <wdt FDID> <inst> <places.pkl> <NavX.lua> <workdir> <step> [from] [count]
#   places.pkl from wmo_places.py. step "scan" (placements from..from+count -> workdir/pp_<uid>.pkl),
#   then "links" (-> workdir/links.pkl + report), then "lua <out.lua>".
import sys, os, math, struct, pickle, time, heapq, re
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from casc import Casc
from adt import chunks
import wmo

D, CFG, WDT, INST, PL, NAV, WORK, STEP = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5], sys.argv[6], sys.argv[7], sys.argv[8]
os.makedirs(WORK, exist_ok=True)
TILE = 1600.0 / 3; CHUNK = TILE / 16; TCELL = CHUNK / 8; ORIGIN = 32 * TILE
MERGE = float(os.environ.get("PASSAGES_MERGE", 1.6))  # floors closer than this in one column are one floor
NOHEAD = os.environ.get("PASSAGES_NOHEAD") == "1"  # debug: ignore head room
BLOCKED = {}
WALL_INNER = float(os.environ.get("PASSAGES_WALL", 0.25))  # walls count only within this of a column's middle (0.5 = whole column)
CELL = 1.5; STEPUP = float(os.environ.get("PASSAGES_STEP", 1.3)); HEAD = 2.0; FOOT = float(os.environ.get("PASSAGES_FOOT", 0.9)); FLOOR_NZ = float(os.environ.get("PASSAGES_NZ", 0.64))
DOOR_DZ = 1.5      # floor within this of the ground = you can walk in/out here
RUN = 7.0
t0 = time.time()

# ---------- the shipped walkable map (node ids must match NavX.lua) ----------
A = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+/'
DEC = {ch: i for i, ch in enumerate(A)}
DIRS8 = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]
def load_nav(path):
    nodes = {}   # id -> (x, y, swim, [neighbour ids])
    for line in open(path, encoding='ascii'):
        m = re.match(r'\[(\d+)\]="([^"]*)"', line)
        if not m: continue
        key = int(m.group(1)); s = m.group(2); ty, tx = divmod(key, 64); p = 0
        def nxt():
            nonlocal p
            v = DEC[s[p]]; p += 1; return v
        for ci in range(256):
            n = nxt()
            cy, cx = divmod(ci, 16); gx, gy = tx * 16 + cx, ty * 16 + cy
            for k in range(n):
                pos, fl, deg = nxt(), nxt(), nxt()
                r, c = divmod(pos, 8)
                e = []
                for _ in range(deg):
                    v = nxt(); d, pc = divmod(v, 8)
                    e.append(((gy + DIRS8[d][1]) * 1024 + gx + DIRS8[d][0]) * 8 + pc)
                if fl & 2:
                    for _ in range(nxt()):
                        d, pc = nxt(), nxt()
                        ngx, ngy = (gx + DIRS8[d][0], gy + DIRS8[d][1]) if d < 8 else (gx, gy)
                        e.append((ngy * 1024 + ngx) * 8 + pc)
                nodes[(gy * 1024 + gx) * 8 + k] = (ORIGIN - (gy * 8 + r + 0.5) * TCELL, ORIGIN - (gx * 8 + c + 0.5) * TCELL, fl & 1, e)
    return nodes

# ---------- ground cells and piece labels (same rules as build_nav.py) ----------
MAXSLOPE = 1.2; SWIM_DEPTH = 1.6
BAD_LIQUID = {3, 4, 7, 8, 11, 12, 15, 19, 20, 21}
def tile_cells(adt):
    H = np.full((129, 129), np.nan, dtype=np.float32); M = np.full((128, 128), np.nan, dtype=np.float32)
    water = np.full((128, 128), np.nan, dtype=np.float32); bad = np.zeros((128, 128), dtype=bool); mh2o = None
    for tag, p, sz in chunks(adt):
        if tag == 'MH2O': mh2o = (p, sz)
        elif tag == 'MCNK':
            h = adt[p:p + 128]; ix, iy = struct.unpack('<II', h[4:12]); pz = struct.unpack('<f', h[0x70:0x74])[0]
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
                if oex: ex = int.from_bytes(adt[base + oex: base + oex + (w * hh + 7) // 8], 'little')
                for yy in range(hh):
                    for xx in range(w):
                        if ex is not None and not (ex >> (yy * w + xx)) & 1: continue
                        r, col = cy * 8 + yo + yy, cx * 8 + xo + xx
                        if r < 128 and col < 128:
                            water[r, col] = mx if np.isnan(water[r, col]) else max(water[r, col], mx)
                            if lt in BAD_LIQUID: bad[r, col] = True
    a, b, cc, d = H[:-1, :-1], H[:-1, 1:], H[1:, :-1], H[1:, 1:]; m = M
    edge = np.nanmax(np.stack([abs(a - b), abs(cc - d), abs(a - cc), abs(b - d)]), axis=0) / TCELL
    diag = np.nanmax(np.stack([abs(m - a), abs(m - b), abs(m - cc), abs(m - d)]), axis=0) / (TCELL * 0.7071)
    slope = np.fmax(edge, diag); ground = np.nanmean(np.stack([a, b, cc, d]), axis=0)
    out = np.zeros((128, 128), dtype=np.uint8); ok = ~np.isnan(slope)
    out[ok & (slope <= MAXSLOPE)] = 1
    depth = water - ground; out[~np.isnan(depth) & (depth > SWIM_DEPTH)] = 2
    out[~np.isnan(depth) & (depth > 0) & bad] = 0; out[np.isnan(ground)] = 0
    return out, ground
def chunk_labels(cells):
    lab = [[0] * 8 for _ in range(8)]; pieces = []
    for r in range(8):
        for col in range(8):
            if cells[r][col] and not lab[r][col]:
                n = len(pieces) + 1; stack = [(r, col)]; lab[r][col] = n; members = []
                while stack:
                    y, x = stack.pop(); members.append((y, x))
                    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        yy, xx = y + dy, x + dx
                        if 0 <= yy < 8 and 0 <= xx < 8 and cells[yy][xx] and not lab[yy][xx]:
                            lab[yy][xx] = n; stack.append((yy, xx))
                pieces.append(members)
    order = sorted(range(len(pieces)), key=lambda i: -len(pieces[i]))
    keep = [i for i in order if len(pieces[i]) >= 2][:8]
    remap = {i + 1: k + 1 for k, i in enumerate(keep)}
    return [[remap.get(v, 0) for v in row] for row in lab]

c = None
def casc():
    global c
    if c is None: c = Casc(D, CFG)
    return c
_maid = None
def maid():
    global _maid
    if _maid is None:
        w = casc().read_fdid(WDT)
        for tag, p, sz in chunks(w):
            if tag == 'MAID': _maid = struct.unpack('<%dI' % (sz // 4), w[p:p + sz])
    return _maid
GT = {}
def ground_tile(tx, ty):
    k = (tx, ty)
    if k not in GT:
        f = os.path.join(WORK, 'g_%d_%d.pkl' % k)
        if os.path.exists(f): GT[k] = pickle.load(open(f, 'rb'))
        else:
            fid = maid()[(ty * 64 + tx) * 8] if 0 <= tx < 64 and 0 <= ty < 64 else 0
            if not fid: GT[k] = None
            else:
                cells, hgt = tile_cells(casc().read_fdid(fid))
                labs = np.zeros((128, 128), dtype=np.int8)
                cl = cells.tolist()
                for cy in range(16):
                    for cx in range(16):
                        l = chunk_labels([row[cx * 8: cx * 8 + 8] for row in cl[cy * 8: cy * 8 + 8]])
                        labs[cy * 8: cy * 8 + 8, cx * 8: cx * 8 + 8] = np.array(l, dtype=np.int8)
                GT[k] = (labs, hgt.astype(np.float32))
            pickle.dump(GT[k], open(f, 'wb'))
    return GT[k]
def ground_at(wx, wy):
    """(node id, ground z) of the walkable piece under a world point, or None."""
    col, row = int((ORIGIN - wy) / TCELL), int((ORIGIN - wx) / TCELL)
    g = ground_tile(col // 128, row // 128)
    if g is None: return None
    lab, hgt = g; l = int(lab[row % 128, col % 128])
    if not l: return None
    gx, gy = col // 8, row // 8
    return (gy * 1024 + gx) * 8 + l - 1, float(hgt[row % 128, col % 128])

# ---------- one placed model -> walkable floors inside it ----------
GROUPS = {}
def model_tris(fd):
    if fd not in GROUPS:
        n, gf = wmo.root_groups(casc(), fd)
        F, W = [], []
        for f in gf:
            try: v, t = wmo.group_tris(casc(), f)
            except Exception: continue
            if not t: continue
            V = np.array(v, dtype=np.float64)
            T = np.array([(a, b, cc) for a, b, cc, fl, mat in t if not fl or (fl & 0x08) or ((fl & 0x20) and not (fl & 0x04))])
            if not len(T): continue
            P = V[T]; nrm = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
            l = np.linalg.norm(nrm, axis=1); ok = l > 1e-9
            nz = np.zeros(len(P)); nz[ok] = nrm[ok, 2] / l[ok]
            F.append(P[nz >= FLOOR_NZ]); W.append(P[nz < FLOOR_NZ])
        GROUPS[fd] = (np.concatenate(F) if F else np.zeros((0, 3, 3)), np.concatenate(W) if W else np.zeros((0, 3, 3)))
    return GROUPS[fd]

def Rm(axis, deg):
    t = math.radians(deg); c_, s_ = math.cos(t), math.sin(t)
    if axis == 'x': return np.array([[1, 0, 0], [0, c_, -s_], [0, s_, c_]])
    if axis == 'y': return np.array([[c_, 0, s_], [0, 1, 0], [-s_, 0, c_]])
    return np.array([[c_, -s_, 0], [s_, c_, 0], [0, 0, 1]])
# How the x/z tilt of a placement applies is not settled (tools/terrain/tilt_test.py was not
# decisive), so a tilted model tries each choice and keeps the one whose floors meet the ground best.
TILTS = [(ax, sa, sb, o) for ax in (('x', 'y'), ('y', 'x')) for sa in (1, -1) for sb in (1, -1) for o in (0, 1)]
def tilt_matrix(choice, rx, rz):
    ax, sa, sb, o = choice
    A_, B_ = Rm(ax[0], sa * rx), Rm(ax[1], sb * rz)
    return A_ @ B_ if o == 0 else B_ @ A_
def place(P, wx, wy, wz, yaw, scale, T=None):
    s = scale / 1024.0 if scale else 1.0
    M = Rm('z', yaw + 180) @ (T if T is not None else np.eye(3))
    return ((P.reshape(-1, 3) * s) @ M.T + np.array([wx, wy, wz])).reshape(P.shape).astype(np.float32)
def best_tilt(F0, wx, wy, wz, rx, ry, rz, scale):
    pts = F0.mean(1); pts = pts[::max(1, len(pts) // 400)]
    best = None
    for ch in TILTS:
        T = tilt_matrix(ch, rx, rz)
        q = place(pts, wx, wy, wz, ry, scale, T); hit = 0
        for x, y, z in q:
            g = ground_at(x, y)
            if g and abs(g[1] - z) < 1.0: hit += 1
        if best is None or hit > best[0]: best = (hit, T)
    return best[1]

def sample_cols(tris, spacing, x0, y0, NY, inner=0.0):
    """inner > 0: keep only points within the middle of a column (walls of a narrow, rounded
    tunnel brush every 1.5-yd column at knee height, but not its middle)."""
    ks, zs = [], []
    def put(p):
        fi = (p[:, 0] - x0) / CELL; fj = (p[:, 1] - y0) / CELL
        if inner:
            m = (np.abs(fi % 1 - 0.5) <= inner) & (np.abs(fj % 1 - 0.5) <= inner); p, fi, fj = p[m], fi[m], fj[m]
        i = fi.astype(np.int64); j = fj.astype(np.int64)
        ks.append(i * NY + j); zs.append(p[:, 2])
    if not len(tris): return np.zeros(0, np.int64), np.zeros(0)
    put(tris.mean(1))
    e = np.maximum(np.linalg.norm(tris[:, 1] - tris[:, 0], axis=1), np.maximum(np.linalg.norm(tris[:, 2] - tris[:, 0], axis=1), np.linalg.norm(tris[:, 2] - tris[:, 1], axis=1)))
    k = np.ceil(e / spacing).astype(int)
    for kk in np.unique(k):
        if kk <= 1: continue
        sel = tris[k == kk]
        for i in range(kk + 1):
            for j in range(kk + 1 - i):
                a, b = i / kk, j / kk
                put(sel[:, 0] * (1 - a - b) + sel[:, 1] * a + sel[:, 2] * b)
    k = np.concatenate(ks); z = np.concatenate(zs)
    q = np.unique(k * 8192 + np.clip(((z + 1000) * 4).astype(np.int64), 0, 8191))
    return q // 8192, (q % 8192) / 4.0 - 1000

def scan_one(ref, wx, wy, wz, rx, ry, rz, scale):
    return scan_group([(ref, wx, wy, wz, rx, ry, rz, scale)])

def scan_group(members):
    """Floors of several placed models together: a tunnel is often built from cave pieces that
    touch, and only all of them together lead from one mouth to the other."""
    Fs, Ws = [], []
    for ref, wx, wy, wz, rx, ry, rz, scale in members:
        F0, W0 = model_tris(ref)
        if not len(F0) and not len(W0): continue
        T = best_tilt(F0, wx, wy, wz, rx, ry, rz, scale) if len(F0) and (abs(rx) > 0.5 or abs(rz) > 0.5) else None
        if len(F0): Fs.append(place(F0, wx, wy, wz, ry, scale, T))
        if len(W0): Ws.append(place(W0, wx, wy, wz, ry, scale, T))
    if not Fs: return None
    F = np.concatenate(Fs); W = np.concatenate(Ws) if Ws else np.zeros((0, 3, 3), np.float32)
    allp = np.concatenate([F.reshape(-1, 3), W.reshape(-1, 3)]) if len(W) else F.reshape(-1, 3)
    mn, mx = allp.min(0), allp.max(0)
    x0, y0 = float(mn[0]), float(mn[1])
    NX = int((mx[0] - x0) / CELL) + 1; NY = int((mx[1] - y0) / CELL) + 1
    if NX * NY > 4_000_000: return 'big'
    key, fz = sample_cols(F, CELL * 0.6, x0, y0, NY)
    wk, wz_ = sample_cols(W, 0.3 if WALL_INNER else 0.6, x0, y0, NY, WALL_INNER)
    floors = {}; pk, pz = -1, -1e9
    for k, z in zip(key.tolist(), fz.tolist()):
        # a steep ramp rises more than a sample step inside one column: one floor, not a floor
        # with another just overhead (which would count as a ceiling and close the tunnel)
        if k == pk and z - pz < MERGE: floors[k][-1] = z; pz = z; continue
        floors.setdefault(k, []).append(z); pk, pz = k, z
    obst = {}
    if len(wk):
        st_ = np.flatnonzero(np.r_[True, wk[1:] != wk[:-1]]); en = np.r_[st_[1:], len(wk)]
        for a_, b_ in zip(st_.tolist(), en.tolist()): obst[int(wk[a_])] = wz_[a_:b_]
    for k, zs in floors.items():
        if len(zs) > 1: obst[k] = np.sort(np.concatenate([obst.get(k, np.array([])), np.array(zs)]))
    nodes = {}
    for k, zs in floors.items():
        ob = obst.get(k); good = []
        for z in zs:
            if ob is not None and len(ob):
                lo, hi = np.searchsorted(ob, z + FOOT), np.searchsorted(ob, z + HEAD)
                if hi > lo:
                    if NOHEAD: BLOCKED[(k // NY, k % NY, round(z, 1))] = (float(ob[lo]), k in floors and len(floors[k]) > 1)
                    else: continue
            good.append(z)
        if good: nodes[(k // NY, k % NY)] = good
    # doors: floor cells that sit on walkable ground
    doors = {}
    for (i, j), zs in nodes.items():
        x, y = x0 + (i + .5) * CELL, y0 + (j + .5) * CELL
        g = ground_at(x, y)
        if not g: continue
        for a, z in enumerate(zs):
            if abs(g[1] - z) <= DOOR_DZ: doors[(i, j, a)] = g[0]
    if len(set(doors.values())) < 2: return None
    return dict(x0=x0, y0=y0, nodes=nodes, doors=doors)

def neigh(nodes, i, j, z):
    for (di, dj) in DIRS8:
        zs = nodes.get((i + di, j + dj))
        if not zs: continue
        b = min(range(len(zs)), key=lambda a: abs(zs[a] - z))
        if abs(zs[b] - z) <= STEPUP * (1.414 if di and dj else 1):
            if di and dj and not (nodes.get((i + di, j)) and nodes.get((i, j + dj))): continue
            yield (i + di, j + dj, b), CELL * (1.414 if di and dj else 1)

def inner_paths(r):
    """For each ground node touched: shortest walk inside the model to every other ground node touched.
    Returns {(ga, gb): (dist, [(x, y) ...])}."""
    nodes, doors = r['nodes'], r['doors']
    by = {}
    for k, g in doors.items(): by.setdefault(g, []).append(k)
    gs = sorted(by, key=lambda g: -len(by[g]))[:40]
    out = {}
    for ga in gs:
        dist = {}; prev = {}; h = []
        for k in by[ga]: dist[k] = 0; heapq.heappush(h, (0, k))
        found = {}
        while h:
            d, k = heapq.heappop(h)
            if d > dist.get(k, 1e18): continue
            if d > 1500: break
            g = doors.get(k)
            if g is not None and g != ga and g not in found: found[g] = (d, k)
            i, j, a = k
            for nb, w in neigh(nodes, i, j, nodes[(i, j)][a]):
                nd = d + w
                if nd < dist.get(nb, 1e18): dist[nb] = nd; prev[nb] = k; heapq.heappush(h, (nd, nb))
        for gb, (d, k) in found.items():
            if gb not in gs or (gb, ga) in out: continue
            pts = []
            while k is not None:
                pts.append((r['x0'] + (k[0] + .5) * CELL, r['y0'] + (k[1] + .5) * CELL)); k = prev.get(k)
            pts.reverse()
            out[(ga, gb)] = (d, pts[::max(1, int(8 / CELL))] + [pts[-1]])
    return out

BIG = os.environ.get('PASSAGES_BIG') == '1'   # big models (cities, Blackrock Mountain): slow, run one at a time
def clusters(P):
    """Placements whose boxes touch (within 4 yd) -> {key uid: [member uids]} (cached in WORK)."""
    f = os.path.join(WORK, 'clusters.pkl')
    if os.path.exists(f): return pickle.load(open(f, 'rb'))
    us = sorted(P); par = {u: u for u in us}
    def root(u):
        while par[u] != u: par[u] = par[par[u]]; u = par[u]
        return u
    E = np.array([P[u][7] for u in us]); M = 4.0
    for a in range(len(us)):
        e = E[a]
        hit = np.flatnonzero((E[:, 0] <= e[3] + M) & (E[:, 3] >= e[0] - M) & (E[:, 2] <= e[5] + M) & (E[:, 5] >= e[2] - M) & (E[:, 1] <= e[4] + M) & (E[:, 4] >= e[1] - M))
        for b in hit:
            ra, rb = root(us[a]), root(us[b])
            if ra != rb: par[max(ra, rb)] = min(ra, rb)
    out = {}
    for u in us: out.setdefault(root(u), []).append(u)
    pickle.dump(out, open(f, 'wb'))
    return out

def cluster_box(P, mem):
    E = np.array([P[u][7] for u in mem]); return E[:, 0].min(), E[:, 2].min(), E[:, 3].max(), E[:, 5].max()

ONLY = int(os.environ.get('PASSAGES_ONLY', 0))   # rescan just this cluster (by key uid)
if STEP == 'scan':
    P = pickle.load(open(PL, 'rb'))
    CL = clusters(P)
    done = 0
    PART = [int(q) for q in os.environ.get('PASSAGES_PART', '0/1').split('/')]   # n/m: every m-th cluster, for runs side by side
    for idx, (key, mem) in enumerate(sorted(CL.items(), key=lambda kv: len(kv[1]))):
        if idx % PART[1] != PART[0]: continue
        f = os.path.join(WORK, 'pp_%d.pkl' % key)
        if ONLY and key != ONLY: continue
        if os.path.exists(f) and not ONLY: continue
        if time.time() - t0 > 110: break
        b = cluster_box(P, mem)
        if (b[2] - b[0]) * (b[3] - b[1]) > 600 * 600 and not BIG: res = 'big'
        else:
            try:
                r = scan_group([(P[u][0],) + tuple(P[u][1:7]) + (P[u][9],) for u in mem])
                res = r if isinstance(r, str) or r is None else inner_paths(r)
            except Exception as ex:
                res = 'error %s' % ex
        pickle.dump(res, open(f, 'wb')); done += 1
    left = sum(1 for k in CL if not os.path.exists(os.path.join(WORK, 'pp_%d.pkl' % k)))
    print('clusters', len(CL), 'scanned', done, 'left', left, '%.0fs' % (time.time() - t0), file=sys.stderr)
    sys.exit(0)

if STEP in ('links', 'lua'):
    P = pickle.load(open(PL, 'rb'))
    G = load_nav(NAV)
    print('nav nodes', len(G), '%.0fs' % (time.time() - t0), file=sys.stderr)
    extra = {}
    def ground_dist(a, b, limit):
        """Ground walk cost from a to b (swim x8 like the game), up to limit; inf if longer."""
        if a not in G or b not in G: return float('inf')
        dist = {a: 0}; h = [(0, a)]
        bx, by_ = G[b][0], G[b][1]
        while h:
            d, n = heapq.heappop(h)
            if n == b: return d
            if d > dist.get(n, 1e18): continue
            x, y, sw, e = G[n]
            for m in e + [o for o, _ in extra.get(n, [])]:
                if m not in G: continue
                mx_, my_, msw, _ = G[m]
                lk = [w for o, w in extra.get(n, []) if o == m]
                w = lk[0] if lk else math.hypot(mx_ - x, my_ - y) * ((8 if sw else 1) + (8 if msw else 1)) / 2
                nd = d + w
                if nd < dist.get(m, 1e18) and nd + math.hypot(mx_ - bx, my_ - by_) <= limit:
                    dist[m] = nd; heapq.heappush(h, (nd, m))
        return float('inf')
    cands = []; stats = {}
    for uid, v in sorted(P.items()):
        f = os.path.join(WORK, 'pp_%d.pkl' % uid)
        if not os.path.exists(f): stats['unscanned'] = stats.get('unscanned', 0) + 1; continue
        res = pickle.load(open(f, 'rb'))
        if isinstance(res, str): stats[res.split()[0]] = stats.get(res.split()[0], 0) + 1; continue
        if not res: continue
        for (ga, gb), (d, pts) in res.items():
            if ga not in G or gb not in G: continue
            straight = math.hypot(G[ga][0] - G[gb][0], G[ga][1] - G[gb][1])
            if straight < 25 and d < 40: continue   # a doorway next to itself
            cands.append((d, ga, gb, pts, uid, v[0]))
    print('candidate pairs', len(cands), stats, '%.0fs' % (time.time() - t0), file=sys.stderr)
    links = []
    for d, ga, gb, pts, uid, ref in sorted(cands):
        gd = ground_dist(ga, gb, d * 1.5 + 60)
        if gd <= d * 1.5 + 60: continue
        links.append((ga, gb, d, pts, uid, ref, gd))
        extra.setdefault(ga, []).append((gb, d)); extra.setdefault(gb, []).append((ga, d))
    pickle.dump(links, open(os.path.join(WORK, 'links.pkl'), 'wb'))
    models = {}
    for l in links: models.setdefault(l[4], []).append(l)
    print('links', len(links), 'in', len(models), 'models', '%.0fs' % (time.time() - t0), file=sys.stderr)
    for uid, ls in sorted(models.items(), key=lambda kv: -max(l[6] - l[2] for l in kv[1]))[:60]:
        v = P[uid]; l = max(ls, key=lambda l: l[6] - l[2])
        print('  wmo %s at %.0f,%.0f: %d links, best: inside %.0f yd vs ground %s' % (v[0], v[1], v[2], len(ls), l[2], 'none' if l[6] == float('inf') else '%.0f' % l[6]), file=sys.stderr)
    if STEP == 'lua':
        OUT = sys.argv[9]
        with open(OUT, 'w', encoding='ascii', newline='\n') as f:
            f.write("-- Generated by MapPal tools/terrain/build_passages.py from Forever's map files. Do not edit.\n")
            f.write('-- Tunnels, caves and other walk-through models that the ground map cannot see: two-way links\n')
            f.write('-- between ground nodes, with the way through as world points (x, y, x, y, ...).\n')
            f.write('local _, ns = ...\nns.navLinks = ns.navLinks or {}\nns.navLinks[%d] = ns.navLinks[%d] or {}\nlocal L = ns.navLinks[%d]\n' % (INST, INST, INST))
            for ga, gb, d, pts, uid, ref, gd in links:
                f.write('L[#L + 1] = { a = %d, b = %d, secs = %.1f, walk = true, pts = { %s } }\n' % (ga, gb, d / RUN, ', '.join('%.1f, %.1f' % p for p in pts)))
        print('wrote', OUT, os.path.getsize(OUT), file=sys.stderr)
