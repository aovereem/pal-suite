# Builds ResellPal's GoldData.lua (the Farm tab's data): every open-world gold farm GoldPal can rank.
#   mobs   (DropPal's Enemies.lua loot + coin, clustered spawns, skinning loot)
#   herbs / ore per zone (node loot, how many nodes are up at once)
#   fishing per zone (fishing loot, skill the zone needs, a school spot)
# plus each item's name, quality, vendor price, bind-on-pickup flag and a price
# snapshot from ResellPal's hourly data (sold median, sales a day), used only
# when no Pal has a newer price in game.
# Usage: python3 -I build_goldpal.py <ClassicDB .sql> <pfQuest dir> <DropPal/tools dir> <DropPal Enemies.lua>
#                                     <MapPal Gather.lua> <ResellPal Data.lua> <out Data.lua> <date>
# Sources: CMaNGOS classic-db (GPL-3.0), pfQuest (MIT) spawn coordinates, Efficient Games data via DropPal (CC BY 4.0).
import sys, re, math, collections, statistics
SQL, PFQ, DPT, ENEMIES, GATHER, RESELL, OUT, DATE = sys.argv[1:9]
sys.path.insert(0, DPT)
import sqlread

sql = open(SQL, encoding='utf8', errors='replace').read()
def rows(t): return sqlread.rows(sql, t)

# ---------------------------------------------------------------- zones
# classic AreaTable zone id -> uiMapID (the map the game opens for that zone)
AREA_UIMAP = {
    14: 1411, 215: 1412, 17: 1413, 36: 1416, 45: 1417, 3: 1418, 4: 1419, 85: 1420, 130: 1421, 28: 1422,
    139: 1423, 267: 1424, 47: 1425, 1: 1426, 51: 1427, 46: 1428, 12: 1429, 41: 1430, 10: 1431, 38: 1432,
    44: 1433, 33: 1434, 8: 1435, 40: 1436, 11: 1437, 141: 1438, 148: 1439, 331: 1440, 400: 1441, 406: 1442,
    405: 1443, 357: 1444, 15: 1445, 440: 1446, 16: 1447, 361: 1448, 490: 1449, 493: 1450, 1377: 1451, 618: 1452,
    1519: 1453, 1637: 1454, 1537: 1455, 1638: 1456, 1657: 1457, 1497: 1458,
}
CITIES = {1519, 1637, 1537, 1638, 1657, 1497}

def pfq_table(path, key):
    """pfQuest data file -> {id: [(x, y, zone, respawn), ...]} (+ 'fac' / 'lvl' for units)."""
    src = open(path, encoding='utf8', errors='replace').read()
    out = {}
    for m in re.finditer(r'^  \[(\d+)\] = \{\n(.*?)^  \},', src, re.M | re.S):
        body = m.group(2)
        coords = [(float(a), float(b), int(c), int(d)) for a, b, c, d in
                  re.findall(r'\{ ([\d.]+), ([\d.]+), (\d+), (\d+) \}', body)]
        fac = re.search(r'\["fac"\] = "(\w+)"', body)
        out[int(m.group(1))] = {'coords': coords, 'fac': fac.group(1) if fac else ''}
    return out

def pfq_names(path):
    src = open(path, encoding='utf8', errors='replace').read()
    return {int(a): b.replace("\\'", "'") for a, b in re.findall(r'^  \[(\d+)\] = "(.*)",$', src, re.M)}

units = pfq_table(PFQ + '/db/units.lua', 'units')
objects = pfq_table(PFQ + '/db/objects.lua', 'objects')
zone_names = pfq_names(PFQ + '/db/enUS/zones.lua')
obj_names = pfq_names(PFQ + '/db/enUS/objects.lua')

# world yards <-> zone % : fit per zone from creatures with exactly one spawn in both sources
ctpl = {r['Entry']: r for r in rows('creature_template')}
alt = collections.defaultdict(list)
for r in rows('creature_spawn_entry'): alt[r['guid']].append(r['entry'])
cspawn = collections.defaultdict(list)   # npc -> [(map, wx, wy, respawn)]
for r in rows('creature'):
    if r['map'] not in (0, 1): continue
    for e in ([r['id']] if r['id'] else alt.get(r['guid'], [])):
        cspawn[e].append((r['map'], r['position_x'], r['position_y'], r['spawntimesecsmin'] or 300))
pairs = collections.defaultdict(list)
for e, sp in cspawn.items():
    u = units.get(e)
    if len(sp) == 1 and u and len(u['coords']) == 1 and u['coords'][0][2] in AREA_UIMAP:
        mp, wx, wy, _ = sp[0]
        x, y, z, _ = u['coords'][0]
        pairs[z].append((mp, wx, wy, x, y))
fit = {}   # zone -> (map, ax, bx, cx, ay, by, cy): x% = ax*wx + bx*wy + cx
def lstsq(P, idx):
    # normal equations for 3 unknowns
    import itertools
    A = [[0] * 3 for _ in range(3)]; B = [0] * 3
    for p in P:
        v = (p[1], p[2], 1.0); t = p[idx]
        for i in range(3):
            B[i] += v[i] * t
            for j in range(3): A[i][j] += v[i] * v[j]
    # solve 3x3
    M = [A[i] + [B[i]] for i in range(3)]
    for c in range(3):
        piv = max(range(c, 3), key=lambda r: abs(M[r][c])); M[c], M[piv] = M[piv], M[c]
        if abs(M[c][c]) < 1e-12: return None
        for r in range(3):
            if r != c:
                f = M[r][c] / M[c][c]
                for k in range(4): M[r][k] -= f * M[c][k]
    return [M[i][3] / M[i][i] for i in range(3)]
for z, P in pairs.items():
    maps = collections.Counter(p[0] for p in P); mp = maps.most_common(1)[0][0]
    P = [p for p in P if p[0] == mp]
    if len(P) < 6: continue
    for _ in range(3):   # drop outliers (pfQuest coords that belong to another spawn)
        fx, fy = lstsq(P, 3), lstsq(P, 4)
        if not fx or not fy: break
        err = [math.hypot(fx[0] * p[1] + fx[1] * p[2] + fx[2] - p[3], fy[0] * p[1] + fy[1] * p[2] + fy[2] - p[4]) for p in P]
        keep = [p for p, e in zip(P, err) if e < 1.5]
        if len(keep) == len(P) or len(keep) < 6: break
        P = keep
    if fx and fy: fit[z] = (mp, fx, fy)
def yards_per_pct(z):
    f = fit.get(z)
    if not f: return None
    _, fx, fy = f
    # 1 % of the zone in yards, from the inverse scale
    return 1.0 / math.sqrt(abs(fx[0] * fy[1] - fx[1] * fy[0]))
def to_zone(z, wx, wy):
    _, fx, fy = fit[z]
    return fx[0] * wx + fx[1] * wy + fx[2], fy[0] * wx + fy[1] * wy + fy[2]
missing = [z for z in AREA_UIMAP if z not in fit]
print('zone fits:', len(fit), 'missing:', [zone_names.get(z) for z in missing], file=sys.stderr)

# ---------------------------------------------------------------- items + loot
items = {}
for r in rows('item_template'):
    items[r['entry']] = r
refs = collections.defaultdict(list)
for r in rows('reference_loot_template'): refs[r['entry']].append(r)

def resolve(entries, mult=1.0, out=None, depth=0):
    """loot rows -> {item: expected count per loot}; quest-only rows (negative chance) skipped."""
    out = out if out is not None else collections.defaultdict(float)
    groups = collections.defaultdict(list)
    for r in entries:
        if r['ChanceOrQuestChance'] < 0: continue
        if r['groupid']: groups[r['groupid']].append(r)
        else: one(r, r['ChanceOrQuestChance'] / 100.0, mult, out, depth)
    for g in groups.values():
        explicit = sum(r['ChanceOrQuestChance'] for r in g if r['ChanceOrQuestChance'] > 0)
        zero = [r for r in g if r['ChanceOrQuestChance'] == 0]
        share = max(0.0, 100.0 - explicit) / len(zero) if zero else 0
        for r in g:
            c = r['ChanceOrQuestChance'] if r['ChanceOrQuestChance'] > 0 else share
            one(r, c / 100.0, mult, out, depth)
    return out
def one(r, chance, mult, out, depth):
    if r['mincountOrRef'] < 0:
        if depth < 4: resolve(refs.get(-r['mincountOrRef'], []), mult * chance * max(1, r['maxcount']), out, depth + 1)
        return
    out[r['item']] += mult * chance * (r['mincountOrRef'] + r['maxcount']) / 2.0

def loot_table(t):
    d = collections.defaultdict(list)
    for r in rows(t): d[r['entry']].append(r)
    return d
skin_loot = loot_table('skinning_loot_template')
go_loot = loot_table('gameobject_loot_template')
fish_loot = loot_table('fishing_loot_template')

used_items = set()
def loot_str(exp, max_n=10, min_exp=0.004):
    """{item: expected} -> 'id:exp,...' keeping items worth listing"""
    out = []
    for it, e in sorted(exp.items(), key=lambda kv: -kv[1] * max(1, vendor(kv[0]), baked_price(kv[0]))):
        if it not in items or e < min_exp: continue
        if items[it]['class'] == 12: continue   # quest items
        out.append('%d:%s' % (it, fmt(e)))
        used_items.add(it)
        if len(out) >= max_n: break
    return ','.join(out)
def fmt(v):
    s = ('%.4f' % v).rstrip('0').rstrip('.')
    return s[1:] if s.startswith('0.') else s
def vendor(it):
    r = items.get(it); return r['SellPrice'] if r else 0

# ---------------------------------------------------------------- price snapshot from ResellPal
baked = {}
rsrc = open(RESELL, encoding='utf8', errors='replace').read()
stamp = re.search(r'\bt = (\d+)', rsrc)
PRICES_AT = int(stamp.group(1)) if stamp else 0
items_block = rsrc[rsrc.index('items = {'):]
items_block = items_block[:items_block.index('\n}')]
for a, b in re.findall(r'^\[(\d+)\]="([^"]*)"', items_block, re.M):
    head = b.split('|')[0].split(',')
    try:
        per7, med7 = float(head[0]), float(head[1])
        per1, med1 = float(head[2]), float(head[3])
    except (ValueError, IndexError):
        continue
    med = min(med7, med1) if med1 > 0 else med7
    baked[int(a)] = (int(med), per7)
def baked_price(it): return baked.get(it, (0, 0))[0] * 0.95

# ---------------------------------------------------------------- mobs
ENEMY = {}
for m in re.finditer(r'^\[(\d+)\]="(.*)",$', open(ENEMIES, encoding='latin-1').read(), re.M):
    ENEMY[int(m.group(1))] = m.group(2).split('|')

def clusters(points, R=180.0, max_n=2, min_n=4):
    pts = list(points); out = []
    while pts and len(out) < max_n:
        best = None
        for p in pts:
            near = [q for q in pts if math.hypot(q[0] - p[0], q[1] - p[1]) <= R]
            if not best or len(near) > len(best[1]): best = (p, near)
        if len(best[1]) < min_n: break
        cx = sum(q[0] for q in best[1]) / len(best[1]); cy = sum(q[1] for q in best[1]) / len(best[1])
        members = [q for q in pts if math.hypot(q[0] - cx, q[1] - cy) <= R]
        if len(members) < min_n: members = best[1]
        nn = []
        for q in members:
            d = min((math.hypot(q[0] - o[0], q[1] - o[1]) for o in members if o is not q), default=R)
            nn.append(d)
        out.append({'x': cx, 'y': cy, 'n': len(members), 'gap': statistics.median(nn),
                    'respawn': statistics.median(q[2] for q in members)})
        ids = set(map(id, members))
        pts = [q for q in pts if id(q) not in ids]
    return out

def zone_of(npc_or_obj_coords, mp, wx, wy):
    """pick the zone for a world point: among zones the pfQuest coords mention, the one whose fit lands it inside."""
    best = None
    for z in sorted(set(c[2] for c in npc_or_obj_coords)):
        if z not in fit or fit[z][0] != mp or z not in AREA_UIMAP: continue
        x, y = to_zone(z, wx, wy)
        if -2 <= x <= 102 and -2 <= y <= 102:
            d = min(math.hypot(c[0] - x, c[1] - y) for c in npc_or_obj_coords if c[2] == z)
            if not best or d < best[0]: best = (d, z, x, y)
    return best

mobs_out = []
for npc, sp in cspawn.items():
    t = ctpl.get(npc); e = ENEMY.get(npc); u = units.get(npc)
    if not t or not e or not u: continue
    if t['NpcFlags'] or (t['UnitFlags'] & 0x1000) or (t['UnitFlags'] & 0x2000000): continue
    if t['Rank'] != 0: continue                       # elites, rares, bosses: not a solo farm
    if 'H' in u['fac'] or 'A' in u['fac']: continue   # friendly to a faction (town folk, guards)
    name = e[0]
    if '(' in name or name.startswith('[') or 'Trigger' in name: continue
    loot = {}
    for part in e[2].split(','):
        if not part: continue
        bits = part.split(':')
        it, ch = int(bits[0]), float(bits[1])
        if 'q' in bits[2:]: continue
        stack = 1.0
        for b in bits[2:]:
            if b.startswith('x'): stack = float(b[1:])
        loot[it] = ch / 100.0 * stack
    coin = 0
    if e[7]:
        lo, _, hi = e[7].partition('-'); coin = (float(lo) + float(hi or lo)) / 2
    skin = resolve(skin_loot.get(t['SkinningLootId'], [])) if t['SkinningLootId'] else {}
    hp = e[12].lstrip('~')
    hp = hp.split('-'); hp = (float(hp[0]) + float(hp[-1])) / 2 if hp[0] else 0
    lv = e[8].split('-'); lmin, lmax = int(lv[0]), int(lv[-1])
    for mp in (0, 1):
        pts = [(wx, wy, rs) for m2, wx, wy, rs in sp if m2 == mp]
        for c in clusters(pts):
            zz = zone_of(u['coords'], mp, c['x'], c['y'])
            if not zz: continue
            _, z, x, y = zz
            if z in CITIES: continue
            ls = loot_str(loot)
            ss = loot_str(skin, 4) if skin else ''
            if not ls and not coin and not ss: continue
            mobs_out.append('m|%d|%s|%d|%.1f|%.1f|%d-%d|%d|%d|%d|%d|%d|%s|%s' % (
                npc, name, AREA_UIMAP[z], x, y, lmin, lmax, hp, coin, c['n'], c['respawn'], c['gap'], ls, ss))
print('mob spots:', len(mobs_out), file=sys.stderr)

# ---------------------------------------------------------------- herbs + ore
gsrc = open(GATHER, encoding='utf8').read()
gtypes = re.findall(r'\{ name = "([^"]+)", kind = "(\w+)", skill = (\d+)', gsrc)
gt_by_name = {n: (k, int(s)) for n, k, s in gtypes}
gotpl = {r['entry']: r for r in rows('gameobject_template')}
pool_rows = list(rows('pool_gameobject'))
pool_of = {r['guid']: r['pool_entry'] for r in pool_rows}
pool_chance = {r['guid']: r['chance'] for r in pool_rows}
pool_max = {r['entry']: r['max_limit'] for r in rows('pool_template')}
pool_members = collections.defaultdict(list)
for r in pool_rows: pool_members[r['pool_entry']].append(r['guid'])
mother = {r['pool_id']: r['mother_pool'] for r in rows('pool_pool')}
mother_kids = collections.Counter(mother.values())
go_by_entry = collections.defaultdict(list)
for r in rows('gameobject'):
    if r['map'] in (0, 1): go_by_entry[r['id']].append(r)
def spawn_up(guid):
    """chance this spawn is the one up: its share inside its pool, times its pool's share of the mother pool"""
    p = pool_of.get(guid)
    if p is None: return 1.0
    members = pool_members[p]
    mx = pool_max.get(p, 0) or len(members)
    explicit = sum(pool_chance[g] for g in members if pool_chance[g] > 0)
    zero = sum(1 for g in members if pool_chance[g] == 0)
    c = pool_chance[guid]
    share = (c / 100.0) if c > 0 else (max(0.0, 100.0 - explicit) / 100.0 / max(1, zero))
    share = min(1.0, share * mx) if c == 0 else min(1.0, share)
    m = mother.get(p)
    if m is not None:
        share *= min(1.0, (pool_max.get(m, 0) or mother_kids[m]) / float(mother_kids[m]))
    return share
def up_share(spawns):
    return sum(spawn_up(r['guid']) for r in spawns) / max(1, len(spawns))

gather = collections.defaultdict(lambda: collections.defaultdict(lambda: {'n': 0, 'pts': []}))   # (kind, zone) -> type -> ...
type_loot, type_skill, type_share, type_respawn = {}, {}, {}, {}
for entry, tpl in gotpl.items():
    g = gt_by_name.get(tpl['name'])
    if not g or tpl['type'] != 3: continue
    kind, skill = g
    spawns = go_by_entry.get(entry, [])
    o = objects.get(entry)
    if not spawns or not o: continue
    exp = resolve(go_loot.get(tpl['data1'], []))
    if not exp: continue
    tname = tpl['name']
    type_loot[tname] = exp if tname not in type_loot else type_loot[tname]
    type_skill[tname] = skill
    type_share[tname] = up_share(spawns)
    type_respawn[tname] = statistics.median([r['spawntimesecsmin'] or 300 for r in spawns])
    for c in o['coords']:
        z = c[2]
        if z not in AREA_UIMAP or z in CITIES: continue
        rec = gather[(kind, z)][tname]
        rec['n'] += 1; rec['pts'].append((c[0], c[1]))
gather_out = []
for (kind, z), types in gather.items():
    ypp = yards_per_pct(z)
    if not ypp: continue
    allpts = [p for rec in types.values() for p in rec['pts']]
    # densest 25% square of the zone as the spot to start from
    best = max(allpts, key=lambda p: sum(1 for q in allpts if abs(q[0] - p[0]) < 12 and abs(q[1] - p[1]) < 12))
    parts = []
    for tname, rec in sorted(types.items(), key=lambda kv: type_skill[kv[0]]):
        up = rec['n'] * type_share[tname]
        if tname == 'Black Lotus': up = min(up, 1.0)   # one at a time per zone, whatever the spawn list says
        if up < 1.5: continue
        parts.append('%s:%d:%.1f:%d:%s' % (tname, type_skill[tname], up, type_respawn[tname], loot_str(type_loot[tname], 6, 0.01)))
    if not parts: continue
    area = (100 * ypp) ** 2
    gather_out.append('%s|%d|%s|%d|%.1f|%.1f|%d|%s' % ('h' if kind == 'herb' else 'o', z, zone_names.get(z, '?'),
                      AREA_UIMAP[z], best[0], best[1], int(area / 1000), ';'.join(parts)))
print('gather zones:', len(gather_out), file=sys.stderr)

# ---------------------------------------------------------------- fishing
fish_skill = {r['entry']: r['skill'] for r in rows('skill_fishing_base_level')}
schools = collections.defaultdict(list)
for entry, tpl in gotpl.items():
    if tpl['type'] == 25 and entry in objects:
        for c in objects[entry]['coords']: schools[c[2]].append((c[0], c[1]))
fish_out = []
for z in AREA_UIMAP:
    if z not in fish_loot: continue
    exp = resolve(fish_loot[z])
    ls = loot_str(exp, 8, 0.005)
    if not ls: continue
    pts = schools.get(z)
    if pts:
        best = max(pts, key=lambda p: sum(1 for q in pts if abs(q[0] - p[0]) < 8 and abs(q[1] - p[1]) < 8))
    else:
        best = (-1, -1)
    fish_out.append('f|%d|%s|%d|%.1f|%.1f|%d|%s' % (z, zone_names.get(z, '?'), AREA_UIMAP[z], best[0], best[1],
                    fish_skill.get(z, 0), ls))
print('fishing zones:', len(fish_out), file=sys.stderr)

# ---------------------------------------------------------------- auction houses (where to sell)
AUCTIONEER = 0x1000 if False else 4096
ahs = []
for e, t in ctpl.items():
    if not (t['NpcFlags'] & 4096) or not t['Name'].startswith('Auctioneer'): continue
    u = units.get(e)
    if not u or not u['coords']: continue
    c = u['coords'][0]
    if c[2] not in AREA_UIMAP: continue
    fac = u['fac'] or 'AH'
    ahs.append((zone_names.get(c[2], '?'), AREA_UIMAP[c[2]], c[0], c[1], fac, t['Name']))
# the town, not the zone it sits in (Thunder Bluff's auctioneers are on the Mulgore map)
AH_TOWN = {1412: 'Thunder Bluff', 1438: 'Darnassus', 1434: 'Booty Bay', 1446: 'Gadgetzan', 1452: 'Everlook'}
seen = set(); ah_out = []
for z, m, x, y, fac, n in sorted(ahs):
    z = AH_TOWN.get(m, z)
    key = (m, fac)
    if key in seen: continue
    seen.add(key); ah_out.append('{ zone = "%s", mapID = %d, x = %.1f, y = %.1f, fac = "%s", npc = "%s" },' % (z, m, x, y, fac, n.replace('"', '')))

# ---------------------------------------------------------------- write
with open(OUT, 'w', encoding='utf8', newline='\n') as fo:
    fo.write('-- Generated by ResellPal tools/build_golddata.py (%s). Do not edit.\n' % DATE)
    fo.write('-- Loot, spawns and fishing: CMaNGOS classic-db (GPL-3.0); spawn coordinates and zone names: pfQuest (MIT);\n')
    fo.write('-- Forever drop rates and coin via DropPal: Data from Efficient Games (https://efficient.games), CC BY 4.0.\n')
    fo.write('-- ns.farms: kind|id|name|uiMap|x|y|... (see GoldFarms.lua for each kind\'s fields). items[id] = "|quality|vendor|bop|price|perDay" (no names: they come from the game).\n')
    fo.write('local _, ns = ...\nlocal D = {}\nns.GoldData = D\nD.BUILT = "%s"\nD.PRICES_AT = %d\n' % (DATE, PRICES_AT))
    fo.write('D.ZONES = {%s}\n' % ', '.join('[%d]="%s"' % (m, zone_names.get(z, '?')) for z, m in sorted(AREA_UIMAP.items(), key=lambda kv: kv[1])))
    fo.write('D.AH = {\n%s\n}\n' % '\n'.join(ah_out))
    fo.write('D.farms = {\n')
    for line in mobs_out + gather_out + fish_out:
        fo.write('"%s",\n' % line.replace('\\', '\\\\').replace('"', '\\"'))
    fo.write('}\nD.items = {\n')
    for it in sorted(used_items):
        r = items[it]
        bp = baked.get(it)
        fo.write('[%d]="|%d|%d|%s|%s|%s",\n' % (it, r['Quality'], r['SellPrice'],
                 '1' if r['bonding'] == 1 else '', bp[0] if bp else '', fmt(bp[1]) if bp else ''))
    fo.write('}\n')
print('items:', len(used_items), file=sys.stderr)
