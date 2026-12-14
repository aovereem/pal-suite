# build_dquests.py <QuestieDB repo> <classic-db full.sql> <QuestPal tools dir> <out DungeonQuests.lua> <date>
# Quest targets inside dungeons: who to kill, what to loot (and from whom), what to click, with world spots
# from CMaNGOS classic-db spawns on the instance map. The game shows only quests in your log, so no faction filter.
import sys, os, re, json, math
QDB, SQL, QPT, OUT, DATE = sys.argv[1:6]
sys.path.insert(0, QPT); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, '/mnt/project-files/AddOns/DropPal/tools')
import sqlread
# QuestPal's own QuestieDB reader (quests with Forever fixes, items, npcs, objects)
src = open(os.path.join(QPT, 'build.py')).read().split("json.dump(res, open(OUT,'w'))")[0]
sys.argv = ['build.py', QDB, 'Horde', 'WARLOCK', '/dev/null']
g = {'__file__': os.path.join(QPT, 'build.py'), '__name__': 'qp'}
exec(compile(src, 'questpal-build', 'exec'), g)
quests, items, npcs, objs = g['quests'], g['items'], g['npcs'], g['objs']
MAPS = [33, 34, 36, 43, 47, 48, 70, 90, 109, 129, 189, 209, 229, 230, 289, 329, 349, 389, 429, 409, 249, 469, 309, 509, 531, 533]
sql = open(SQL, encoding='utf-8', errors='replace').read()
ALL = {}
def spawns(table):
    out = {}; tot = ALL.setdefault(table, {})
    for r in sqlread.rows(sql, table):
        m = int(r['map']); i = int(r['id'])
        tot[i] = tot.get(i, 0) + 1
        if m in MAPS: out.setdefault(i, []).append((m, float(r['position_x']), float(r['position_y']), float(r['position_z'])))
    return out
CS, GS = spawns('creature'), spawns('gameobject')
def mostly_here(table, i, m, sp):
    # a target counts for this dungeon only if at least half of all its spawns are inside it
    here = sum(1 for s in sp if s[0] == m)
    return here * 2 >= max(1, ALL[table].get(i, 0))
print('creature ids', len(CS), 'object ids', len(GS), file=sys.stderr)
def ints(v):
    if isinstance(v, dict): return [x for x in v.values() if isinstance(x, int)]
    return [v] if isinstance(v, int) else []
def cluster(pts, r=18, cap=6):
    groups = []
    for x, y, z in pts:
        for gp in groups:
            if math.hypot(gp[0] - x, gp[1] - y) < r and abs(gp[2] - z) < 8: gp[3] += 1; break
        else: groups.append([x, y, z, 1])
    groups.sort(key=lambda gp: -gp[3])
    return groups[:cap]
def name_of(db, i):
    e = db.get(i); return e.get(1) if isinstance(e, dict) and isinstance(e.get(1), str) else None
out = {}
for qid, q in quests.items():
    if not isinstance(qid, int) or not isinstance(q.get(1), str): continue
    ob = q.get(10)
    if not isinstance(ob, dict): continue
    per = {}  # map -> objectives
    def add(kind, text, who, whoName, ids_sp, item=None, table='creature', ids=None):
        bym = {}
        for (m, x, y, z) in ids_sp: bym.setdefault(m, []).append((x, y, z))
        for m, pts in bym.items():
            if not any(mostly_here(table, i, m, ids_sp) for i in (ids or [who])): continue
            per.setdefault(m, []).append(dict(k=kind, t=text, who=whoName, id=who, item=item, at=cluster(pts, cap=4), n=len(pts)))
    for o in (ob.get(1) or {}).values():          # kill
        if isinstance(o, dict) and isinstance(o.get(1), int):
            n = name_of(npcs, o[1]); add('kill', o.get(2) if isinstance(o.get(2), str) else None, o[1], n, CS.get(o[1], []))
    for o in (ob.get(5) or {}).values():          # kill credit: any of several
        if isinstance(o, dict):
            ids = ints(o.get(1)); base = o.get(2)
            sp = [s for i in ids for s in CS.get(i, [])]
            add('kill', o.get(3) if isinstance(o.get(3), str) else None, base, name_of(npcs, base) if isinstance(base, int) else None, sp, ids=ids)
    for o in (ob.get(2) or {}).values():          # use an object
        if isinstance(o, dict) and isinstance(o.get(1), int):
            n = name_of(objs, o[1]); add('use', o.get(2) if isinstance(o.get(2), str) else None, o[1], n, GS.get(o[1], []), table='gameobject')
    for o in (ob.get(3) or {}).values():          # collect an item: from its droppers / containers
        if not (isinstance(o, dict) and isinstance(o.get(1), int)): continue
        it = items.get(o[1]); iname = it.get(1) if isinstance(it, dict) else None
        if not isinstance(it, dict): continue
        # trade goods and world drops (cloth, ore, essences...) drop from everyone: no spot is worth marking
        if it.get(12) != 12 and len(ints(it.get(2))) > 10: continue
        for nid in ints(it.get(2)):
            add('loot', iname, nid, name_of(npcs, nid), CS.get(nid, []), o[1])
        for oid in ints(it.get(3)):
            add('use', iname, oid, name_of(objs, oid), GS.get(oid, []), o[1], table='gameobject')
    for m, lst in per.items():
        keep, seen = [], {}
        for o in sorted(lst, key=lambda o: -o['n']):
            key = (o['k'], o['item'] or ('id', o['id']))
            seen[key] = seen.get(key, 0) + 1
            if o['item'] and seen[key] > 4: continue
            keep.append(o)
        lst = keep
        out.setdefault(m, []).append(dict(q=qid, n=q[1], lv=q.get(5) if isinstance(q.get(5), int) else 0, o=lst))
def esc(s): return (s or '').replace('\\', '\\\\').replace('"', '\\"')
L = ['-- MapPal dungeon quest targets (generated %s by tools/maps/build_dquests.py).' % DATE,
     '-- Sources: QuestieDB Forever quest objectives + item drop sources (Questie, GPL-3.0); spots: CMaNGOS classic-db spawns (GPL-3.0).',
     '-- QUESTS[instanceID] = { {q=questID, n=name, o={ {k="kill"|"loot"|"use", who=name, id=npc/object, item=itemID, t=text, at="x,y,z,count;..."} } } }',
     'local _, ns = ...', 'local DM = ns.DungeonMap', 'DM.QUESTS = DM.QUESTS or {}']
tot = 0
for m in sorted(out):
    L.append('DM.QUESTS[%d] = {' % m)
    for q in sorted(out[m], key=lambda e: (e['lv'], e['q'])):
        os_ = []
        for o in q['o']:
            at = ';'.join('%.1f,%.1f,%.1f,%d' % tuple(a) for a in o['at'])
            parts = ['k="%s"' % o['k'], 'who="%s"' % esc(o['who'] or '?'), 'id=%d' % (o['id'] or 0), 'at="%s"' % at]
            if o['item']: parts.append('item=%d' % o['item'])
            if o['t']: parts.append('t="%s"' % esc(o['t']))
            os_.append('{ ' + ', '.join(parts) + ' }')
        L.append('\t{ q=%d, n="%s", o={ %s } },' % (q['q'], esc(q['n']), ', '.join(os_))); tot += 1
    L.append('}')
open(OUT, 'w', newline='\n').write('\n'.join(L) + '\n')
print('quests', tot, 'maps', len(out), 'bytes', os.path.getsize(OUT), file=sys.stderr)
