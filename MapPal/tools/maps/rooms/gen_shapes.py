#!/usr/bin/env python3
"""Room shapes for MapPal's "you are here" room highlight, from cells.py output (floor cells, 1.5 yd grid).
usage: gen_shapes.py <cells dir> <pages.json> <Maps dir> <out DungeonRoomShapes.lua>
Per room name: cells split into connected parts (4-neighbour, height step < 3 yd), parts under 20 cells dropped.
Each part: page (most sampled cells drawn there), median z, fill = rectangles on a 3 yd grid, outline = boundary
loops on the 1.5 yd grid simplified (Douglas-Peucker, 1.5 cells). Stored as strings of integers (grid units)."""
import sys, json, os, math
from collections import Counter, deque
from PIL import Image
KEYS = {"BFD": 48, "BRD": 230, "BRS": 229, "DM": 429, "DMines": 36, "Gnomer": 90, "Maraudon": 349, "RFD": 129,
        "SM1": 189, "SM2": 189, "SM3": 189, "SM4": 189, "ST": 109, "Scholo": 289, "Uldaman": 70, "WC": 43, "MC": 409, "BWL": 469, "Naxx": 533, "NaxxF": 533}
SKIP = {"Blackrock Spire", "Stormwind Stockade", "Cleft of Shadow"}
G = 1.5
CD, PJ, MD, OUT = sys.argv[1:5]
pages = json.load(open(PJ)); imgs = {}
def img(tex):
    if tex not in imgs: imgs[tex] = Image.open(os.path.join(MD, os.path.basename(tex) + ".tga")).convert("RGBA")
    return imgs[tex]
def drawn(p, x, y, z):
    if p["floor"] and not (p["floor"][0] - 2 <= z <= p["floor"][1] + 2): return False
    u = (p["left"] - y) / p["ypp"] / p["px"]; v = (p["top"] - x) / p["ypp"] / p["px"]
    if not (0 <= u <= 1 and 0 <= v <= 1): return False
    im = img(p["tex"]); W, H = im.size; px = im.getpixel((min(W - 1, int(u * W)), min(H - 1, int(v * H))))
    return px[3] > 0 and sum(px[:3]) > 60

def parts_of(cells):
    left = dict(cells); out = []
    while left:
        k, z = next(iter(left.items())); del left[k]
        q = deque([k]); comp = {k: z}
        while q:
            i, j = q.popleft(); zz = comp[(i, j)]
            for n in ((i+1, j), (i-1, j), (i, j+1), (i, j-1)):
                if n in left and abs(left[n] - zz) < 3:
                    comp[n] = left.pop(n); q.append(n)
        out.append(comp)
    return out

def rects(cells):
    """cells: set of (i,j) on the 3 yd grid -> rectangles (i0, j0, w, h), greedy: runs along j, merged down i."""
    left = set(cells); out = []
    for (i, j) in sorted(cells):
        if (i, j) not in left: continue
        w = 1
        while (i, j + w) in left: w += 1
        h = 1
        while all((i + h, j + t) in left for t in range(w)): h += 1
        for a in range(h):
            for t in range(w): left.discard((i + a, j + t))
        out.append((i, j, w, h))
    return out

def loops(cells):
    """boundary of a set of unit cells -> closed loops of corner points (i, j)."""
    edges = {}
    for (i, j) in cells:
        # directed edges, counter-clockwise around the cell, only where the neighbour is empty
        if (i, j - 1) not in cells: edges.setdefault((i + 1, j), []).append((i, j))
        if (i + 1, j) not in cells: edges.setdefault((i + 1, j + 1), []).append((i + 1, j))
        if (i, j + 1) not in cells: edges.setdefault((i, j + 1), []).append((i + 1, j + 1))
        if (i - 1, j) not in cells: edges.setdefault((i, j), []).append((i, j + 1))
    out = []
    while edges:
        s = next(iter(edges)); loop = [s]; cur = s
        while True:
            nx = edges[cur].pop()
            if not edges[cur]: del edges[cur]
            if nx == s: break
            loop.append(nx); cur = nx
            if cur not in edges: break
        if len(loop) >= 4: out.append(loop)
    return out

def dp(pts, tol):
    if len(pts) < 3: return pts
    a, b = pts[0], pts[-1]; dx, dy = b[0] - a[0], b[1] - a[1]; L = math.hypot(dx, dy) or 1e-9
    far, fi = 0, 0
    for k in range(1, len(pts) - 1):
        d = abs(dy * (pts[k][0] - a[0]) - dx * (pts[k][1] - a[1])) / L
        if d > far: far, fi = d, k
    if far <= tol: return [a, b]
    return dp(pts[:fi + 1], tol)[:-1] + dp(pts[fi:], tol)

def simplify(loop, tol=1.5):
    # split the closed loop at its farthest point from the start, simplify both halves
    s = loop[0]; f = max(range(len(loop)), key=lambda k: (loop[k][0] - s[0]) ** 2 + (loop[k][1] - s[1]) ** 2)
    a = dp(loop[:f + 1], tol); b = dp(loop[f:] + [loop[0]], tol)
    return a[:-1] + b[:-1]

out = {}; stats = Counter()
for key, iid in KEYS.items():
    data = json.load(open(os.path.join(CD, "cells_%s.json" % key)))
    names = {}
    for g in data:
        nm = g["desc"].replace("\x92", "'").strip()
        if nm in SKIP: continue
        d = names.setdefault(nm, {})
        for i, j, z in g["cells"]:
            if (i, j) not in d or z < d[(i, j)]: d[(i, j)] = z
    for nm, cells in names.items():
        for comp in parts_of(cells):
            if len(comp) < 20: continue
            zs = sorted(comp.values()); zm = zs[len(zs) // 2]
            votes = Counter()
            ks = list(comp.items()); step = max(1, len(ks) // 80)
            for (i, j), z in ks[::step]:
                for p in pages[str(iid)]:
                    if drawn(p, (i + .5) * G, (j + .5) * G, z): votes[p["i"]] += 1
            if not votes: stats["nopage"] += 1; continue
            pg = votes.most_common(1)[0][0]
            coarse = {(i // 2, j // 2) for (i, j) in comp}
            R = rects(coarse)
            O = []
            for l in loops(set(comp)):
                sl = simplify(l)
                O.append(sl if len(sl) >= 3 else l)
            if not O: continue
            out.setdefault(iid, []).append((nm, pg, round(zm, 1), R, O))
            stats["parts"] += 1; stats["rects"] += len(R); stats["pts"] += sum(len(l) for l in O)
with open(OUT, "w") as fo:
    fo.write("-- MapPal room shapes (generated by tools/maps/rooms/gen_shapes.py from the game's WMO floors), for the\n")
    fo.write("-- \"you are here\" room highlight. DM.ROOMSHAPES[id] = { { name, page, z, fill, outline } }:\n")
    fo.write("-- fill = \"i,j,w,h ...\" rectangles on a 3 yd grid (world x = i*3, y = j*3), outline = loops \"i,j i,j ...|...\" on a 1.5 yd grid\n")
    fo.write("local _, ns = ...\nlocal DM = ns.DungeonMap\nDM.ROOMSHAPES = DM.ROOMSHAPES or {}\n")
    for iid in sorted(out):
        fo.write("DM.ROOMSHAPES[%d] = {\n" % iid)
        for nm, pg, zm, R, O in sorted(out[iid], key=lambda r: (r[0], r[1])):
            f = " ".join("%d,%d,%d,%d" % r for r in R)
            o = "|".join(" ".join("%d,%d" % p for p in l) for l in O)
            fo.write('\t{ "%s", %d, %.1f, "%s", "%s" },\n' % (nm.replace('"', '\\"'), pg, zm, f, o))
        fo.write("}\n")
print(dict(stats), {k: len(v) for k, v in out.items()}, os.path.getsize(OUT))
