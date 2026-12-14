# Builds StatsPal's Enemies.lua: for every creature, the spells it can cast, what it drops (% per kill),
# and its immunities/resistances.
# Sources: CMaNGOS classic-db (GPL-3.0): creature spell lists, EventAI casts, loot tables, spell_template;
# EG Link Forever logs (CC BY 4.0): spells players saw creatures cast on Forever, Forever loot.
# Also each creature's journal facts: level, rank, type, zone, health, armor, melee hit, attack speed.
# usage: python3 -I build_enemies.py <ClassicDB.sql> <eg-link-output-wowf dir> <pfQuest dir> <out Enemies.lua> <date>
import sys, os, json, glob, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sqlread, lualit
CM, EG, PFQ, OUT, DATE = sys.argv[1:6]
sql = open(CM, encoding='utf-8', errors='replace').read()

def table(t, key):
    d = collections.defaultdict(list)
    for r in sqlread.rows(sql, t): d[r[key]].append(r)
    return d

# ---- spells ----
spell = {r['Id']: r for r in sqlread.rows(sql, 'spell_template')}
def visible(sid):
    s = spell.get(sid)
    if not s: return True              # unknown here: let the game decide (Forever spell)
    if s['Attributes'] & 0x40: return False    # passive
    if s['Attributes'] & 0x80: return False    # not shown to players
    if (s['AttributesEx'] or 0) & 0x80000000: return False
    if not s['SpellName']: return False
    return True

ctpl = {r['Entry']: r for r in sqlread.rows(sql, 'creature_template')}
cspells = collections.defaultdict(list)    # entry -> [spell ids] in order of first mention
def addspell(e, sid):
    if sid and sid > 0 and sid not in cspells[e] and visible(sid): cspells[e].append(sid)
for r in sqlread.rows(sql, 'creature_template_spells'):
    for i in range(1, 11): addspell(r['entry'], r['spell%d' % i])
lists = table('creature_spell_list', 'Id')
for e, t in ctpl.items():
    for r in sorted(lists.get(t['SpellList'] or 0, []), key=lambda r: r['Position']):
        addspell(e, r['SpellId'])
SKIP_EVENTS = {5, 7, 8, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 28, 29, 30}   # kills, evade, spellhit, summons, quests, emotes...
for r in sqlread.rows(sql, 'creature_ai_scripts'):
    if r['event_type'] in SKIP_EVENTS: continue
    for a in (1, 2, 3):
        if r['action%d_type' % a] == 11: addspell(r['creature_id'], r['action%d_param1' % a])

# ---- loot (same maths as DropPal's build.py) ----
REF = table('reference_loot_template', 'entry')
CLT = table('creature_loot_template', 'entry')
def roll(rows, depth=0):
    out = {}
    def add(item, p, q, n):
        if p <= 0: return
        op, oq, on = out.get(item, (0, q, n))
        out[item] = (1 - (1 - op) * (1 - p), oq and q, max(on, n))
    def take(r, c, q):
        if r['mincountOrRef'] < 0:
            ref = -r['mincountOrRef']
            if depth < 5 and ref in REF:
                m = max(1, r['maxcount'])
                for it, (p, qq, n) in ref_roll(ref, depth + 1).items():
                    add(it, c * (1 - (1 - p) ** m), q or qq, n)
        else:
            add(r['item'], c, q, (r['mincountOrRef'] + max(r['maxcount'], r['mincountOrRef'])) / 2)
    groups = collections.defaultdict(list)
    for r in rows:
        if r['groupid'] == 0:
            take(r, min(abs(r['ChanceOrQuestChance']) / 100, 1), r['ChanceOrQuestChance'] < 0)
        else:
            groups[r['groupid']].append(r)
    for g in groups.values():
        explicit = [r for r in g if r['ChanceOrQuestChance'] != 0]
        equal = [r for r in g if r['ChanceOrQuestChance'] == 0]
        s = sum(abs(r['ChanceOrQuestChance']) for r in explicit)
        rest = max(0, 100 - s) / 100 / len(equal) if equal else 0
        for r in g:
            c = abs(r['ChanceOrQuestChance']) / 100 if r['ChanceOrQuestChance'] != 0 else rest
            take(r, c, r['ChanceOrQuestChance'] < 0)
    return out
_refc = {}
def ref_roll(ref, depth):
    if ref not in _refc: _refc[ref] = roll(REF[ref], depth)
    return _refc[ref]
def refs_in(rows, seen):
    for r in rows:
        if r['mincountOrRef'] < 0 and -r['mincountOrRef'] not in seen:
            seen.add(-r['mincountOrRef']); refs_in(REF.get(-r['mincountOrRef'], []), seen)
    return seen
lootusers = collections.Counter()
for e, t in ctpl.items():
    if t['LootId'] in CLT:
        for rf in refs_in(CLT[t['LootId']], set()): lootusers[rf] += 1
WIDE = {rf for rf, n in lootusers.items() if n >= 40}   # random "world drop" tables
drops = {}; worldflag = set(); stack = {}
for e, t in ctpl.items():
    rows = CLT.get(t['LootId'])
    if not rows: continue
    wide = set()
    for rf in refs_in(rows, set()):
        if rf in WIDE: wide |= {r['item'] for r in REF[rf] if r['mincountOrRef'] > 0}
    if wide: worldflag.add(e)
    drops[e] = {it: (p, q, 0) for it, (p, q, n) in roll(rows).items() if it not in wide}
    for it, (p, q, n) in roll(rows).items(): stack[(e, it)] = n

# ---- EG Link: what Forever players saw ----
egname = {}; egcast = collections.defaultdict(collections.Counter); egcastname = {}
for f in sorted(glob.glob(EG + '/data/wowf/*/creatures.json')):
    for cid, c in json.load(open(f))['creatures'].items():
        cid = int(cid)
        if c.get('name'): egname[cid] = c['name']
        for sid, s in c.get('combatLog', {}).get('casts', {}).items():
            egcast[cid][int(sid)] += s.get('successes', 0) + s.get('starts', 0)
win = collections.Counter(); share = collections.defaultdict(lambda: [0, 0, 0])
egdrop = collections.defaultdict(collections.Counter)
egqty = collections.defaultdict(collections.Counter)   # (cid) -> item -> quantity
egcopper = collections.Counter(); egcopperwin = collections.Counter()
for f in sorted(glob.glob(EG + '/data/wowf/*/loot.json')):
    d = json.load(open(f))
    for k, s in d['sources'].items():
        parts = k.split('|')
        if len(parts) > 1 or not parts[0].startswith('npc:'): continue   # corpses only (no skinning/pickpocket)
        cid = int(parts[0][4:])
        win[cid] += s.get('windows', 0)
        for iid, v in s.get('items', {}).items():
            egdrop[cid][int(iid)] += v.get('drops', 0); egqty[cid][int(iid)] += v.get('quantity', 0)
        egcopper[cid] += s.get('copper', 0); egcopperwin[cid] += s.get('copperWindows', 0)
    for k, s in d['kills'].items():
        if '|group' in k: continue
        cid = int(k.split('|')[0].split(':')[1])
        a = share[cid]; a[0] += s.get('deaths', 0); a[1] += s.get('empty', 0); a[2] += s.get('unknown', 0)
# Forever pays more coin than the classic tables at higher levels (e.g. level 55: 475c seen vs 144c in the
# tables). Fit copper = a * level^b to Forever's logs and to the classic tables (normal creatures), and scale
# a classic value by the ratio of the two curves at its level.
import math
eglevel = {}
for f in sorted(glob.glob(EG + '/data/wowf/*/creatures.json')):
    for cid, c in json.load(open(f))['creatures'].items():
        if c.get('levels'): eglevel[int(cid)] = max(c['levels'].items(), key=lambda kv: kv[1])[0]
def fit(points):
    pts = [(math.log(l), math.log(c)) for l, c in points if l > 0 and c > 0]
    n = len(pts); mx = sum(x for x, _ in pts) / n; my = sum(y for _, y in pts) / n
    b = sum((x - mx) * (y - my) for x, y in pts) / sum((x - mx) ** 2 for x, _ in pts)
    return lambda L: math.exp(my + b * (math.log(max(L, 1)) - mx))
eg_points = [(int(eglevel[c]), egcopper[c] / egcopperwin[c]) for c in egcopperwin
             if egcopperwin[c] >= 10 and c in eglevel and c in ctpl and ctpl[c]['Rank'] == 0 and int(eglevel[c]) >= 15]
cl_points = [((t['MinLevel'] + t['MaxLevel']) / 2, (t['MinLootGold'] + t['MaxLootGold']) / 2) for t in ctpl.values()
             if t['MaxLootGold'] and t['Rank'] == 0 and t['MinLevel'] >= 15]
EGFIT, CLFIT = fit(eg_points), fit(cl_points)
print('coin fit: level 20/40/55 Forever', [round(EGFIT(l)) for l in (20, 40, 55)], 'classic', [round(CLFIT(l)) for l in (20, 40, 55)], 'from', len(eg_points), 'creatures')
def eg_chance(cid, n):
    w = win[cid]
    if not w: return 0, 0
    de, em, un = share[cid]
    sh = (de - em - un) / (de - un) if de - un > 0 else 1
    return min(1, sh * n / w), de or w
for cid, items in egdrop.items():
    dd = drops.setdefault(cid, {})
    for it, n in items.items():
        p, kills = eg_chance(cid, n)
        if it in dd:
            if kills >= 100: dd[it] = (p, dd[it][1], kills)
        elif (kills >= 20 and n >= 2) or (cid not in ctpl and n >= 1 and kills >= 5):
            dd[it] = (p, False, kills)

# ---- journal facts ----
spawncount = collections.Counter(); cmap = collections.defaultdict(collections.Counter)
for r in sqlread.rows(sql, 'creature'):
    spawncount[r['id']] += 1; cmap[r['id']][r['map']] += 1
MAPS = {33: "Shadowfang Keep", 34: "The Stockade", 36: "The Deadmines", 43: "Wailing Caverns", 47: "Razorfen Kraul",
    48: "Blackfathom Deeps", 70: "Uldaman", 90: "Gnomeregan", 109: "Sunken Temple", 129: "Razorfen Downs",
    189: "Scarlet Monastery", 209: "Zul'Farrak", 229: "Blackrock Spire", 230: "Blackrock Depths", 249: "Onyxia's Lair",
    289: "Scholomance", 309: "Zul'Gurub", 329: "Stratholme", 349: "Maraudon", 389: "Ragefire Chasm", 409: "Molten Core",
    429: "Dire Maul", 469: "Blackwing Lair", 509: "Ruins of Ahn'Qiraj", 531: "Temple of Ahn'Qiraj", 533: "Naxxramas",
    30: "Alterac Valley", 489: "Warsong Gulch", 529: "Arathi Basin"}
pf_units = lualit.load(PFQ + '/db/units.lua')
pf_zones = lualit.load(PFQ + '/db/enUS/zones.lua')
def zone_name(e):
    c = cmap.get(e)
    if c:
        m = c.most_common(1)[0][0]
        if m in MAPS: return MAPS[m]
    cc = collections.Counter()
    for pt in ((pf_units.get(e) or {}).get('coords') or {}).values():
        if isinstance(pt, dict) and 3 in pt: cc[pt[3]] += 1
    if cc: return pf_zones.get(cc.most_common(1)[0][0])
    return None
egzone = {}; eghp = {}; egmelee = {}; eglv = {}
for f in sorted(glob.glob(EG + '/data/wowf/*/creatures.json')):
    for cid, c in json.load(open(f))['creatures'].items():
        cid = int(cid)
        for p in c.get('positions', [])[:1]:
            if p.get('uiMap'): egzone[cid] = p['uiMap']
        lv = [int(l) for l in c.get('levels', {}) if l.isdigit()]
        if lv: eglv[cid] = (min(lv + [eglv.get(cid, (999, 0))[0]]), max(lv + [eglv.get(cid, (0, 0))[1]]))
        cl = c.get('combatLog', {})
        hp = [v for vs in cl.get('maxHealth', {}).values() for v in vs if v]
        if hp:
            a = eghp.get(cid, (10 ** 9, 0)); eghp[cid] = (min(a[0], min(hp)), max(a[1], max(hp)))
        for lvl, m in cl.get('melee', {}).items():
            if m.get('low') and m.get('high'):
                a = egmelee.get(cid, (10 ** 9, 0)); egmelee[cid] = (min(a[0], m['low']), max(a[1], m['high']))
# Forever's creatures have more health and hit harder than the classic tables at high level: scale the
# classic numbers by the median Forever/classic ratio of creatures of similar level that players logged.
import statistics
def ratios(get_eg, get_cl):
    band = collections.defaultdict(list)
    for e, t in ctpl.items():
        a, b = get_eg(e), get_cl(t)
        if a and b and b > 0 and t['Rank'] == 0: band[int((t['MinLevel'] + t['MaxLevel']) / 2) // 5].append(a / b)
    return {k: statistics.median(v) for k, v in band.items() if len(v) >= 3}
HPR = ratios(lambda e: eghp.get(e, (0, 0))[1] or None, lambda t: t['MaxLevelHealth'])
DMR = ratios(lambda e: egmelee.get(e, (0, 0))[1] or None, lambda t: t['MaxMeleeDmg'])
def scale(R, L):
    k = int(L) // 5
    for d in (0, -1, 1, -2, 2):
        if k + d in R: return max(1, R[k + d])
    return 1
print('health x by level band', {k * 5: round(v, 2) for k, v in sorted(HPR.items())})
print('melee x by level band', {k * 5: round(v, 2) for k, v in sorted(DMR.items())})
zones = []; zidx = {}
def Z(name):
    if not name: return ''
    if name not in zidx: zidx[name] = len(zones) + 1; zones.append(name)
    return str(zidx[name])
def facts(e):
    t = ctpl.get(e)
    lo, hi = eglv.get(e, (None, None))
    if t: lo, hi = t['MinLevel'], t['MaxLevel']
    lvl = '' if lo is None else (str(lo) if lo == hi else '%d-%d' % (lo, hi))
    rank = t['Rank'] if t else ''
    ctype = t['CreatureType'] if t else ''
    zn = zone_name(e)
    zone = Z(zn) if zn else ('m%d' % egzone[e] if e in egzone else '')
    L = ((lo or 0) + (hi or 0)) / 2
    if e in eghp: hp = '%d-%d' % eghp[e] if eghp[e][0] != eghp[e][1] else '%d' % eghp[e][0]
    elif t and t['MaxLevelHealth']:
        k = scale(HPR, L); a, b = round(t['MinLevelHealth'] * k), round(t['MaxLevelHealth'] * k)
        hp = ('~' if k > 1.05 else '') + (('%d-%d' % (a, b)) if a != b else str(a))
    else: hp = ''
    if e in egmelee: dmg = '%d-%d' % egmelee[e]
    elif t and t['MaxMeleeDmg']:
        k = scale(DMR, L); a, b = max(1, round(t['MinMeleeDmg'] * k)), max(1, round(t['MaxMeleeDmg'] * k))
        dmg = ('~' if k > 1.05 else '') + '%d-%d' % (a, b)
    else: dmg = ''
    armor = t['Armor'] if t and t['Armor'] else ''
    spd = t['MeleeBaseAttackTime'] if t and t['MeleeBaseAttackTime'] else ''
    return '%s|%s|%s|%s|%s|%s|%s|%s' % (lvl, rank, ctype, zone, hp, armor, dmg, spd)

# ---- write ----
MAXDROPS = 20
def esc(s): return (s or '').replace('\\', '\\\\').replace('"', '\\"').replace('|', '/')
out = {}
for e in set(ctpl) | set(egname):
    t = ctpl.get(e)
    sp = []
    for sid, n in (egcast[e] if e in egcast else collections.Counter()).most_common():
        if visible(sid): sp.append('%df' % sid)
    for sid in cspells.get(e, []):
        if sid not in egcast.get(e, {}): sp.append(str(sid))
    dl = sorted(drops.get(e, {}).items(), key=lambda kv: (not kv[1][1], -kv[1][0], kv[0]))
    # coin per kill: Forever logs when there are enough, else the classic min/max average
    coin = 0
    if egcopperwin[e] >= 10:
        de, em, un = share[e]
        sh = (de - em - un) / (de - un) if de - un > 0 else 1
        coin = egcopper[e] / egcopperwin[e] * sh
    elif t and t['MaxLootGold']:
        L = (t['MinLevel'] + t['MaxLevel']) / 2
        coin = (t['MinLootGold'] + t['MaxLootGold']) / 2 * max(1, EGFIT(L) / CLFIT(L))
    dl = [(it, v) for it, v in dl if v[1] or v[0] >= 0.002][:MAXDROPS]
    dparts = []
    for it, (p, q, n) in dl:
        s = '%d:%s' % (it, '%.3g' % (p * 100))
        if q: s += ':q'
        if n: s += ':n%d' % n
        if n and egdrop[e][it]: cnt = egqty[e][it] / egdrop[e][it]
        else: cnt = stack.get((e, it), 1)
        if cnt >= 1.05: s += ':x%.3g' % cnt
        dparts.append(s)
    school = t['SchoolImmuneMask'] if t else 0
    mech = t['MechanicImmuneMask'] if t else 0
    res = ''
    if t:
        rs = [t['ResistanceFire'], t['ResistanceNature'], t['ResistanceFrost'], t['ResistanceShadow'], t['ResistanceArcane'], t['ResistanceHoly']]
        if any(rs): res = ','.join(str(x) for x in rs)
    # every creature that's out in the world gets a journal page, even with nothing else known
    seen_world = (t and (spawncount[e] or (pf_units.get(e) or {}).get('coords') or t['Rank'] == 3)) or e in egname
    if not (sp or dparts or school or mech or res or coin or seen_world): continue
    name = (t and t['Name']) or egname.get(e) or ''
    out[e] = '%s|%s|%s|%s|%s|%s|%s|%s' % (esc(name), ','.join(sp), ','.join(dparts), 'w' if e in worldflag else '',
                                       school or '', mech or '', res, int(round(coin)) or '') + '|' + facts(e)
lines = ['-- Generated by build_enemies.py on %s. Do not edit by hand.' % DATE,
         '-- Creature spells, loot and immunities: CMaNGOS classic-db (GPL-3.0).',
         '-- Forever casts and drops: Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0.',
         '-- name|spells (f = seen cast on Forever)|item:%[:q quest][:nKills on Forever][:xAverage stack]|w world drops|school immune|mechanic immune|res fire,nature,frost,shadow,arcane,holy|copper per kill',
         '-- |level|rank 0-4|creature type|zone (index into ns.enemyZones, or m<uiMap>)|health (~ = scaled estimate)|armor|melee hit|attack ms',
         'local _, ns = ...', 'ns.ENEMIES_BUILT = "%s"' % DATE, 'ns.enemies = {']
for e in sorted(out): lines.append('[%d]="%s",' % (e, out[e]))
lines.append('}')
lines.append('ns.enemyZones = {')
for z in zones: lines.append('"%s",' % esc(z))
lines.append('}')
open(OUT, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
print('creatures', len(out), 'with spells', sum(1 for v in out.values() if v.split('|')[1]),
      'with Forever casts', sum(1 for v in out.values() if 'f' in v.split('|')[1]),
      'with drops', sum(1 for v in out.values() if v.split('|')[2]), 'bytes', os.path.getsize(OUT))
