# 1.54.2: give each room-outline vertex its own floor height, so the 3D view's "you are here" outline
# sits on the drawn floor (one height per room piece put ramps/terraces tens of yards off).
# usage: python3 add_z.py DungeonRooms.lua <heights dir> > new.lua
# Outline points become "i,j,z" (i, j on the 1.5 yd grid as before, z whole yards); flat map ignores z.
import sys, re, numpy as np
src, hd = sys.argv[1], sys.argv[2]
# (instanceID, page) -> height grid used for that floor's 3D picture (tools/maps/iso batch configs)
G = {(34,1):'R_Stockade',(48,1):'R_BFD',(43,1):'R_WC',(349,1):'R_Maraudon',(70,1):'R_Uldaman',(230,1):'R_BRD',
 (90,3):'R_Gnomer0',(90,2):'R_Gnomer1',(90,1):'R_Gnomer2',(109,3):'R_ST0',(109,2):'R_ST1',(109,1):'R_ST2',
 (33,3):'R_SFK0',(33,2):'R_SFK1',(33,1):'R_SFK2',(36,1):'R_DMines',(47,1):'R_RFK',(129,1):'R_RFD',
 (189,1):'R_SM1',(189,2):'R_SM4',(189,3):'R_SM2',(189,4):'R_SM3',(429,2):'R_DME0',(429,1):'R_DME1',(429,3):'R_DMN',
 (429,5):'R_DMW0',(429,4):'R_DMW1',(409,1):'R_MC',(249,1):'R_Ony',(469,1):'R_BWL0',(469,2):'R_BWL1',
 (531,1):'R_AQ400',(531,2):'R_AQ401',(533,1):'R_Naxx',(533,2):'R_NaxxF',(289,3):'R_Scholo0',(289,2):'R_Scholo1',
 (289,1):'R_Scholo2',(389,1):'R_RFC',(229,3):'R_BRS0',(229,2):'R_BRS1',(229,1):'R_BRS2',(2994,2):'R_Alcaz0',
 (2994,1):'R_Alcaz1',(3065,1):'R_Thanes',(2999,1):'R_Ruins'}
cache = {}
def grid(k):
    if k not in cache:
        d = np.load('%s/%s_Z.npz' % (hd, k)); cache[k] = (d['Z'], float(d['x0']), float(d['y0']), float(d['cell']))
    return cache[k]
cur = None; out = []; stats = [0, 0]
row = re.compile(r'^(\t\{ "[^"]+", )(\d+), (-?[\d.]+), ("[^"]*"), "([^"]*)"( \},?)$')
for line in open(src, encoding='utf-8'):
    line = line.rstrip('\n')
    m = re.match(r'^DM\.ROOMSHAPES\[(\d+)\]', line)
    if m: cur = int(m.group(1))
    r = row.match(line)
    if r and cur is not None and (cur, int(r.group(2))) in G:
        Z, x0, y0, c = grid(G[(cur, int(r.group(2)))]); z0 = float(r.group(3))
        loops = []
        for lp in r.group(5).split('|'):
            pts = [(int(i), int(j)) for i, j, *_ in [p.split(',') for p in lp.lstrip('~').split()]]
            zs = []
            for i, j in pts:
                gi, gj = int(round((i * 1.5 - x0) / c)), int(round((j * 1.5 - y0) / c))
                w = Z[max(0, gi - 3):gi + 4, max(0, gj - 3):gj + 4]; w = w[~np.isnan(w)]
                best = float(w[np.argmin(abs(w - z0))]) if w.size else None
                # far from the piece's height: that spot's floor isn't in the picture (another level): keep the piece's
                zs.append(best if best is not None and abs(best - z0) <= 25 else None)
            n = len(zs)
            # mostly no matching floor in the 3D picture: that part isn't drawn there; "~" = flat map only
            off = sum(1 for z in zs if z is None) > n / 2
            for k in range(n):  # no floor there: borrow the nearest neighbour along the loop
                if zs[k] is None:
                    for s in range(1, n):
                        a, b = zs[(k - s) % n], zs[(k + s) % n]
                        v = a if a is not None else b
                        if v is not None: zs[k] = v; break
                    if zs[k] is None: zs[k] = z0
            for _ in range(2):  # lone spikes (a wall top or a ledge under the edge): level with the neighbours
                for k in range(n):
                    a, b = zs[(k - 1) % n], zs[(k + 1) % n]
                    if abs(zs[k] - a) > 6 and abs(zs[k] - b) > 6 and (zs[k] - a) * (zs[k] - b) > 0: zs[k] = (a + b) / 2
            stats[0] += n; stats[1] += sum(1 for z in zs if abs(z - z0) > 3)
            loops.append(('~' if off else '') + ' '.join('%d,%d,%d' % (i, j, round(z)) for (i, j), z in zip(pts, zs)))
        line = '%s%s, %s, %s, "%s"%s' % (r.group(1), r.group(2), r.group(3), r.group(4), '|'.join(loops), r.group(6))
    out.append(line)
print('\n'.join(out))
sys.stderr.write('points %d, moved >3 yd %d\n' % tuple(stats))
