# Builds DropPal's Data.lua: for every item, its best drop sources with a % per kill/open.
# Sources: CMaNGOS classic-db loot tables (designed chances), pfQuest names/zones,
# EG Link Forever loot logs (what players actually saw on Forever, CC BY 4.0).
import sys, json, glob, collections, math
sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
import sqlread, lualit
CM, PFQ, EG, OUT, DATE = sys.argv[1:6]
sql = open(CM, encoding='utf-8', errors='replace').read()

def loottable(t):
    d = collections.defaultdict(list)
    for r in sqlread.rows(sql, t): d[r['entry']].append(r)
    return d
REF = loottable('reference_loot_template')
CLT = loottable('creature_loot_template')
GLT = loottable('gameobject_loot_template')

def roll(rows, depth=0):
    """item -> (P(at least one), quest) for one loot of this table."""
    out = {}
    def add(item, p, q):
        if p <= 0: return
        op, oq = out.get(item, (0, q))
        out[item] = (1 - (1 - op) * (1 - p), oq and q)
    groups = collections.defaultdict(list)
    for r in rows:
        if r['groupid'] == 0:
            c = abs(r['ChanceOrQuestChance']) / 100; q = r['ChanceOrQuestChance'] < 0
            if r['mincountOrRef'] < 0:
                ref = -r['mincountOrRef']
                if depth < 5 and ref in REF:
                    m = max(1, r['maxcount'])
                    for it, (p, qq) in ref_roll(ref, depth + 1).items():
                        add(it, c * (1 - (1 - p) ** m), q or qq)
            else:
                add(r['item'], min(c, 1), q)
        else:
            groups[r['groupid']].append(r)
    for g in groups.values():
        explicit = [r for r in g if r['ChanceOrQuestChance'] != 0]
        equal = [r for r in g if r['ChanceOrQuestChance'] == 0]
        s = sum(abs(r['ChanceOrQuestChance']) for r in explicit)
        rest = max(0, 100 - s) / 100 / len(equal) if equal else 0
        for r in g:
            c = abs(r['ChanceOrQuestChance']) / 100 if r['ChanceOrQuestChance'] != 0 else rest
            q = r['ChanceOrQuestChance'] < 0
            if r['mincountOrRef'] < 0:
                ref = -r['mincountOrRef']
                if depth < 5 and ref in REF:
                    m = max(1, r['maxcount'])
                    for it, (p, qq) in ref_roll(ref, depth + 1).items():
                        add(it, c * (1 - (1 - p) ** m), q or qq)
            else:
                add(r['item'], c, q)
    return out
_refc = {}
def ref_roll(ref, depth):
    if ref not in _refc: _refc[ref] = roll(REF[ref], depth)
    return _refc[ref]

# creatures
ctpl = {}
for r in sqlread.rows(sql, 'creature_template'):
    ctpl[r['Entry']] = r
spawned = collections.Counter(); cmap = collections.defaultdict(collections.Counter)
for r in sqlread.rows(sql, 'creature'):
    spawned[r['id']] += 1; cmap[r['id']][r['map']] += 1
gmap = collections.defaultdict(collections.Counter)
MAPS = {33: "Shadowfang Keep", 34: "The Stockade", 36: "The Deadmines", 43: "Wailing Caverns", 47: "Razorfen Kraul",
    48: "Blackfathom Deeps", 70: "Uldaman", 90: "Gnomeregan", 109: "Sunken Temple", 129: "Razorfen Downs",
    189: "Scarlet Monastery", 209: "Zul'Farrak", 229: "Blackrock Spire", 230: "Blackrock Depths", 249: "Onyxia's Lair",
    289: "Scholomance", 309: "Zul'Gurub", 329: "Stratholme", 349: "Maraudon", 389: "Ragefire Chasm", 409: "Molten Core",
    429: "Dire Maul", 469: "Blackwing Lair", 509: "Ruins of Ahn'Qiraj", 531: "Temple of Ahn'Qiraj", 533: "Naxxramas",
    30: "Alterac Valley", 489: "Warsong Gulch", 529: "Arathi Basin", 35: "Stormwind Vault", 44: "Old Scarlet Monastery"}
def map_zone(counter):
    if not counter: return None
    return MAPS.get(counter.most_common(1)[0][0])
gtpl = {r['entry']: r for r in sqlread.rows(sql, 'gameobject_template')}
gspawn = collections.Counter()
for r in sqlread.rows(sql, 'gameobject'):
    gspawn[r['id']] += 1; gmap[r['id']][r['map']] += 1

pf_units = lualit.load(PFQ + '/db/units.lua')
pf_unames = lualit.load(PFQ + '/db/enUS/units.lua')
pf_objs = lualit.load(PFQ + '/db/objects.lua')
pf_onames = lualit.load(PFQ + '/db/enUS/objects.lua')
pf_zones = lualit.load(PFQ + '/db/enUS/zones.lua')

def zone_of(coords):
    c = collections.Counter()
    for p in (coords or {}).values():
        if isinstance(p, dict) and 3 in p: c[p[3]] += 1
    if not c: return None
    z = c.most_common(1)[0][0]
    return pf_zones.get(z)

# which ref tables are "world drop" tables (used by many creatures)
refusers = collections.Counter()
def refs_in(rows, seen):
    for r in rows:
        if r['mincountOrRef'] < 0 and -r['mincountOrRef'] not in seen:
            seen.add(-r['mincountOrRef']); refs_in(REF.get(-r['mincountOrRef'], []), seen)
    return seen

sources = collections.defaultdict(dict)  # item -> {('u',id): (p, quest)}
world = collections.defaultdict(lambda: [0, 999, 0, 0])  # item -> [count, minlvl, maxlvl, best p]
lootid_users = collections.defaultdict(list)
for e, r in ctpl.items():
    # skip town folk: vendors/quest givers and faction NPCs flagged PvP-attackable (guards, citizens)
    if r['NpcFlags'] or (r['UnitFlags'] & 0x1000): continue
    if r['LootId'] and (spawned[e] or e in pf_units and pf_units[e].get('coords') or r['Rank'] == 3):
        lootid_users[r['LootId']].append(e)
for lid, users in lootid_users.items():
    if lid not in CLT: continue
    for rf in refs_in(CLT[lid], set()): refusers[rf] += len(users)
WIDE = {rf for rf, n in refusers.items() if n >= 40}
def items_from_wide(rows):
    s = set()
    for rf in refs_in(rows, set()):
        if rf in WIDE: s |= {r['item'] for r in REF[rf] if r['mincountOrRef'] > 0}
    return s
for lid, users in lootid_users.items():
    rows = CLT.get(lid)
    if not rows: continue
    res = roll(rows)
    wide = items_from_wide(rows)
    for it, (p, q) in res.items():
        for e in users:
            if it in wide:
                w = world[it]; w[0] += 1
                w[1] = min(w[1], ctpl[e]['MinLevel']); w[2] = max(w[2], ctpl[e]['MaxLevel']); w[3] = max(w[3], p)
            else:
                old = sources[it].get(('u', e))
                if not old or old[0] < p: sources[it][('u', e)] = (p, q)
for e, r in gtpl.items():
    if r['type'] not in (3, 25) or not r['data1'] or r['data1'] not in GLT: continue
    if not (gspawn[e] or e in pf_objs and pf_objs[e].get('coords')): continue
    for it, (p, q) in roll(GLT[r['data1']]).items():
        old = sources[it].get(('o', e))
        if not old or old[0] < p: sources[it][('o', e)] = (p, q)

# EG Link: what Forever players saw
eg_src = collections.defaultdict(lambda: collections.defaultdict(lambda: [0, 0]))  # item -> (kind,id) -> [drops, windows]
win = collections.Counter(); share = collections.defaultdict(lambda: [0, 0, 0])
egnames = {}; egzone = {}
for f in sorted(glob.glob(EG + '/data/wowf/*/loot.json')):
    d = json.load(open(f))
    for k, s in d['sources'].items():
        parts = k.split('|'); head = parts[0]
        if any(p.startswith('spell') for p in parts[1:]) and not head.startswith('object'): continue
        kind, _, sid = head.partition(':')
        if kind not in ('npc', 'object'): continue
        key = ('u' if kind == 'npc' else 'o', int(sid))
        win[key] += s.get('windows', 0)
        for p in s.get('positions', [])[:1]:
            if p.get('uiMap'): egzone.setdefault(key, p['uiMap'])
        for iid, v in s.get('items', {}).items():
            a = eg_src[int(iid)][key]; a[0] += v.get('drops', 0)
    for k, s in d['kills'].items():
        if '|group' in k: continue
        sid = int(k.split('|')[0].split(':')[1])
        a = share[('u', sid)]; a[0] += s.get('deaths', 0); a[1] += s.get('empty', 0); a[2] += s.get('unknown', 0)
    for k, s in d.get('rolls', {}).items():
        enc = k.split('|')[0].split(':')[1]
        key = ('e', int(enc))
        egnames[key] = s.get('names', {}).get('enUS')
        win[key] += s.get('kills', 0)
        for iid, v in s.get('items', {}).items():
            eg_src[int(iid)][key][0] += v.get('drops', 0)
for f in sorted(glob.glob(EG + '/data/wowf/*/creature_details.enUS.json')):
    for cid, c in json.load(open(f))['creatures'].items():
        egnames.setdefault(('u', int(cid)), c.get('name'))
for f in sorted(glob.glob(EG + '/data/wowf/*/object_details.enUS.json')):
    for oid, o in json.load(open(f))['objects'].items():
        if o.get('name'): egnames[('o', int(oid))] = o['name']  # newest build last wins
enc_boss = {}
for f in sorted(glob.glob(EG + '/data/wowf/*/encounters.json')):
    for eid, e in json.load(open(f))['encounters'].items():
        if e.get('bosses'): enc_boss[int(eid)] = e['bosses'][0]
        egnames.setdefault(('e', int(eid)), e.get('name'))

def eg_chance(key, drops):
    w = win[key]
    if not w: return 0, 0
    if key[0] == 'u':
        de, em, un = share[key]
        sh = (de - em - un) / (de - un) if de - un > 0 else 1
        return min(1, sh * drops / w), de or w
    return min(1, drops / w), w

MIN_SEEN = 20
final = {}
used_u, used_o, used_e = set(), set(), set()
for it in set(sources) | set(eg_src) | set(world):
    cand = {}
    for key, (p, q) in sources.get(it, {}).items():
        cand[key] = (p, q, 0)
    for key, (drops, _) in eg_src.get(it, {}).items():
        p, n = eg_chance(key, drops)
        if key[0] == 'e':
            b = enc_boss.get(key[1])
            if b and ('u', b) in cand: continue  # classic tables already cover this boss
        if key in cand:
            if n >= 100: cand[key] = (p, cand[key][1], n)  # enough Forever kills: trust what players saw
        elif n >= MIN_SEEN and drops >= 2:
            cand[key] = (p, False, n)
        elif it not in sources and it not in world and drops >= 1 and n >= 5:
            cand[key] = (p, False, n)
    best = sorted(cand.items(), key=lambda kv: (-kv[1][0], kv[0]))[:3]
    best = [b for b in best if b[1][0] >= 0.0005]
    parts = []
    for (kind, sid), (p, q, n) in best:
        s = '%s%d:%s' % (kind, sid, ('%.3g' % (p * 100)))
        if q: s += ':q'
        if n: s += ':n%d' % n
        parts.append(s)
        {'u': used_u, 'o': used_o, 'e': used_e}[kind].add(sid)
    if it in world and world[it][0] > 0:
        w = world[it]
        parts.append('w%d-%d:%s' % (w[1], w[2], '%.3g' % (w[3] * 100)))
    if parts: final[it] = ';'.join(parts)

zones = []; zidx = {}
def Z(name):
    if not name: return ''
    if name not in zidx: zidx[name] = len(zones) + 1; zones.append(name)
    return str(zidx[name])
def esc(s): return (s or '').replace('\\', '\\\\').replace('"', '\\"').replace('|', '/')
RANK = {1: 'e', 2: 'R', 3: 'b', 4: 'r'}  # elite, rare elite, boss, rare
lines = ['-- Generated by build.py on %s. Do not edit by hand.' % DATE,
         '-- Loot chances: CMaNGOS classic-db (GPL-3.0) loot tables; names and zones: pfQuest (MIT);',
         '-- Forever-only drops: Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0.',
         'local _, ns = ...', 'ns.BUILT = "%s"' % DATE, 'ns.items = {']
for it in sorted(final): lines.append('[%d]="%s",' % (it, final[it]))
lines.append('}'); lines.append('ns.npcs = {')
for e in sorted(used_u):
    t = ctpl.get(e); pu = pf_units.get(e, {})
    name = pf_unames.get(e) or (t and t['Name']) or egnames.get(('u', e)) or ('npc %d' % e)
    z = map_zone(cmap.get(e)) or zone_of(pu.get('coords'))
    zs = Z(z) if z else ('m%d' % egzone[('u', e)] if ('u', e) in egzone else '')
    lv = ('%d-%d' % (t['MinLevel'], t['MaxLevel'])) if t else ''
    rk = RANK.get(t['Rank'], '') if t else ''
    lines.append('[%d]="%s|%s|%s|%s",' % (e, esc(name), zs, lv, rk))
lines.append('}'); lines.append('ns.objects = {')
for o in sorted(used_o):
    t = gtpl.get(o); po = pf_objs.get(o, {})
    name = pf_onames.get(o) or (t and t['name']) or egnames.get(('o', o)) or ('object %d' % o)
    z = map_zone(gmap.get(o)) or zone_of(po.get('coords'))
    zs = Z(z) if z else ('m%d' % egzone[('o', o)] if ('o', o) in egzone else '')
    lines.append('[%d]="%s|%s",' % (o, esc(name), zs))
lines.append('}'); lines.append('ns.encounters = {')
for e in sorted(used_e): lines.append('[%d]="%s",' % (e, esc(egnames.get(('e', e)) or 'boss')))
lines.append('}'); lines.append('ns.zones = {')
for z in zones: lines.append('"%s",' % esc(z))
lines.append('}')
open(OUT, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
print('items', len(final), 'npcs', len(used_u), 'objects', len(used_o), 'enc', len(used_e), 'zones', len(zones),
      'eg-only items', sum(1 for i in final if i not in sources and i not in world))
