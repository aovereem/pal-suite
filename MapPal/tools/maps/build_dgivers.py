# build_dgivers.py <QuestieDB repo> <classic-db full.sql> <QuestPal tools dir> <bosses.tsv> <out DungeonGivers.lua> <date>
# 1) Quest givers and turn-ins standing INSIDE dungeons (QuestieDB startedBy/finishedBy + CMaNGOS spawns on the instance map).
#    Horde-usable quests only (the author plays Horde). Shown in game as "!" (can accept) and "?" (turn in).
# 2) Boss portraits: creature display id (CMaNGOS creature_template ModelId1) for each boss name on our maps.
#    bosses.tsv = "instanceID<TAB>boss name" dumped from DM.Bosses (see BUILD-CHECKLIST.md).
import sys, os, json, math, re
QDB, SQL, QPT, BOSSES, OUT, DATE = sys.argv[1:7]
sys.path.insert(0, QPT); sys.path.insert(0, '/mnt/project-files/AddOns/DropPal/tools')
import sqlread
src = open(os.path.join(QPT, 'build.py')).read().split("json.dump(res, open(OUT,'w'))")[0]
sys.argv = ['build.py', QDB, 'Horde', 'WARLOCK', '/dev/null']
g = {'__file__': os.path.join(QPT, 'build.py'), '__name__': 'qp'}
exec(compile(src, 'questpal-build', 'exec'), g)
quests, npcs, objs = g['quests'], g['npcs'], g['objs']
MAPS = {33, 34, 36, 43, 47, 48, 70, 90, 109, 129, 189, 209, 229, 230, 289, 329, 349, 389, 429, 409, 249, 469, 309, 509, 531, 533}
sql = open(SQL, encoding='utf-8', errors='replace').read()
def spawns(table):
    out = {}
    for r in sqlread.rows(sql, table):
        m = int(r['map'])
        if m in MAPS: out.setdefault(int(r['id']), []).append((m, float(r['position_x']), float(r['position_y']), float(r['position_z'])))
    return out
CS, GS = spawns('creature'), spawns('gameobject')
HORDE = 2 | 16 | 32 | 128 | 512
EVENT_SORTS = {-404,-402,-378,-376,-375,-374,-370,-369,-366,-364,-41,-22,-21,-368,-365,-25}  # holidays (QuestPal gen.py)
def ints(v):
    if isinstance(v, dict): return [x for x in v.values() if isinstance(x, int)]
    return [v] if isinstance(v, int) else []
def name_of(db, i):
    e = db.get(i); return e.get(1) if isinstance(e, dict) and isinstance(e.get(1), str) else None
# who -> {map, x, y, z, name, give[], take[]}
who = {}
def put(kind, table, i, qid):
    sp = (CS if table == 'n' else GS).get(i)
    if not sp: return
    m, x, y, z = sp[0]
    if not all(s[0] == m for s in sp): return            # stands in several places: not a dungeon NPC
    nm = name_of(npcs if table == 'n' else objs, i)
    if not nm: return
    e = who.setdefault((table, i), dict(m=m, x=x, y=y, z=z, n=nm, give=[], take=[]))
    if qid not in e[kind]: e[kind].append(qid)
used = {}
for qid, q in quests.items():
    if not isinstance(qid, int) or not isinstance(q.get(1), str): continue
    rm = q.get(6) if isinstance(q.get(6), int) else 0
    if rm and not (rm & HORDE): continue
    if q.get(17) in EVENT_SORTS: continue                 # holiday quests: only there during the event
    st, fi = q.get(2) or {}, q.get(3) or {}
    for i in ints(st.get(1) if isinstance(st, dict) else None): put('give', 'n', i, qid)
    for i in ints(st.get(2) if isinstance(st, dict) else None): put('give', 'o', i, qid)
    for i in ints(fi.get(1) if isinstance(fi, dict) else None): put('take', 'n', i, qid)
    for i in ints(fi.get(2) if isinstance(fi, dict) else None): put('take', 'o', i, qid)
for e in who.values():
    for qid in e['give'] + e['take']: used[qid] = True
def esc(s): return (s or '').replace('\\', '\\\\').replace('"', '\\"')
L = ['-- MapPal dungeon quest givers/turn-ins + boss portraits (generated %s by tools/maps/build_dgivers.py).' % DATE,
     '-- Sources: QuestieDB Forever quests (Questie, GPL-3.0); spots and display ids: CMaNGOS classic-db (GPL-3.0).',
     '-- QUESTNPCS[instanceID] = { {name, x, y, z, give={questID...}, take={questID...}} }',
     '-- QINFO[questID] = {name, minLevel, {all of these done}, {any of these done}}',
     '-- BOSSDISPLAY[instanceID][boss name] = creature display id (portrait)',
     'local _, ns = ...', 'local DM = ns.DungeonMap', 'DM.QUESTNPCS, DM.QINFO, DM.BOSSDISPLAY = {}, {}, {}']
bym = {}
for (t, i), e in sorted(who.items()): bym.setdefault(e['m'], []).append(e)
tot = 0
for m in sorted(bym):
    L.append('DM.QUESTNPCS[%d] = {' % m)
    for e in bym[m]:
        L.append('\t{ "%s", %.1f, %.1f, %.1f, give={%s}, take={%s} },' % (esc(e['n']), e['x'], e['y'], e['z'],
                 ','.join(map(str, sorted(e['give']))), ','.join(map(str, sorted(e['take']))))); tot += 1
    L.append('}')
L.append('local Q = DM.QINFO')
for qid in sorted(used):
    q = quests[qid]
    lv = q.get(4) if isinstance(q.get(4), int) else 0
    grp, one = ints(q.get(12)), ints(q.get(13))
    L.append('Q[%d] = { "%s", %d, {%s}, {%s} }' % (qid, esc(q[1]), lv, ','.join(map(str, grp)), ','.join(map(str, one))))
# boss portraits
tmpl = {}
for r in sqlread.rows(sql, 'creature_template'):
    d = r.get('ModelId1') or r.get('ModelId2') or 0
    if r.get('Name') and d: tmpl.setdefault(r['Name'].lower(), []).append((int(r['Entry']), int(d)))
spawned_on = {}
for i, sp in CS.items():
    for s in sp: spawned_on.setdefault(s[0], set()).add(i)
bd, miss = {}, []
for line in open(BOSSES):
    p = line.rstrip('\n').split('\t')
    if len(p) < 2: continue
    m, name = int(p[0]), p[1]
    cands = []
    parts = [name, name.split(' (')[0]] + [x.strip() for x in re.split(r' / |, | and ', name.split(' (')[0])]
    for part in parts:
        cands += tmpl.get(part.lower(), [])
    here = [c for c in cands if c[0] in spawned_on.get(m, ())]
    pick = (here or cands or [None])[0]
    if pick: bd.setdefault(m, {})[name] = pick[1]
    else: miss.append((m, name))
for m in sorted(bd):
    L.append('DM.BOSSDISPLAY[%d] = { %s }' % (m, ', '.join('["%s"]=%d' % (esc(k), v) for k, v in sorted(bd[m].items()))))
open(OUT, 'w', newline='\n').write('\n'.join(L) + '\n')
print('givers', tot, 'quests', len(used), 'portraits', sum(len(v) for v in bd.values()), 'no portrait', len(miss), file=sys.stderr)
print('missing:', miss[:60], file=sys.stderr)
