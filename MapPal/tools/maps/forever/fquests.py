# fquests.py <db.pkl from QuestPal's QuestieDB loader> <out.lua>: quests with targets in Forever's own dungeons.
# No spots (Questie has none there: -1,-1), so objectives carry at="" and show in the boss list, not on the picture.
import sys, pickle
def ints(v):
    if isinstance(v, dict): return [x for x in v.values() if isinstance(x, int)]
    return [v] if isinstance(v, int) else []
d = pickle.load(open(sys.argv[1], 'rb')); quests, items, npcs, objs = d['quests'], d['items'], d['npcs'], d['objs']
Z = {2959: [16544, 16558, 16559, 16560, 16562], 2970: [16550], 2974: [16554], 2994: [16620], 2998: [16732, 16877, 16878, 16879, 16880],
     2999: [16611, 16612, 16614, 16615, 16617], 3001: [16667, 16985], 3039: [16842], 3065: [16919], 3052: [16871], 2981: [16597]}
# QuestPal's loader drops some npcDrops_add traces (e.g. Claws of the Great Bear): read them here too
import re, os
TR = os.path.join(os.environ.get('QDB', '/tmp/dl/qdb'), 'src/corrections/Forever/traces/foreverItemTraces.lua')
for m in re.finditer(r'\[(\d+)\] = \{\n(.*?)\n        \}', open(TR).read(), re.S):
    a = re.search(r'npcDrops_add\] = \{([\d,\s]*)\}', m.group(2))
    if not a: continue
    it = items.setdefault(int(m.group(1)), {})
    have = set(ints(it.get(2))) if isinstance(it, dict) else set()
    add_ = [int(x) for x in a.group(1).replace(' ', '').split(',') if x]
    it[2] = {k + 1: v for k, v in enumerate(sorted(have | set(add_)))}
inst = {z: i for i, zs in Z.items() for z in zs}
def where(db, i):
    e = db.get(i)
    if not isinstance(e, dict): return None
    if e.get(9) in inst: return inst[e[9]]
    for z in (e.get(7) or {}): 
        if z in inst: return inst[z]
def nm(db, i):
    e = db.get(i); return e.get(1) if isinstance(e, dict) and isinstance(e.get(1), str) else None
out = {}
for qid, q in quests.items():
    if not (isinstance(qid, int) and isinstance(q.get(1), str) and isinstance(q.get(10), dict)): continue
    ob, per = q[10], {}
    def add(m, o):
        if m: per.setdefault(m, []).append(o)
    for o in (ob.get(1) or {}).values():
        if isinstance(o, dict) and isinstance(o.get(1), int):
            add(where(npcs, o[1]), dict(k='kill', who=nm(npcs, o[1]), id=o[1], t=o.get(2) if isinstance(o.get(2), str) else None))
    for o in (ob.get(2) or {}).values():
        if isinstance(o, dict) and isinstance(o.get(1), int):
            add(where(objs, o[1]), dict(k='use', who=nm(objs, o[1]), id=o[1], t=o.get(2) if isinstance(o.get(2), str) else None))
    for o in (ob.get(3) or {}).values():
        if not (isinstance(o, dict) and isinstance(o.get(1), int)): continue
        it = items.get(o[1])
        if not isinstance(it, dict): continue
        dr = ints(it.get(2))
        if len(dr) > 10:  # dropped by most mobs there: one line for the whole dungeon
            ms = {where(npcs, n) for n in dr} - {None}
            for m in ms: add(m, dict(k='loot', who='anyone', id=0, item=o[1], t=nm(items, o[1])))
            continue
        for n in dr: add(where(npcs, n), dict(k='loot', who=nm(npcs, n), id=n, item=o[1], t=nm(items, o[1])))
        for g in ints(it.get(3)): add(where(objs, g), dict(k='use', who=nm(objs, g), id=g, item=o[1], t=nm(items, o[1])))
    for m, lst in per.items():
        out.setdefault(m, []).append(dict(q=qid, n=q[1], lv=q.get(5) if isinstance(q.get(5), int) else 0, o=lst))
def esc(s): return (s or '').replace('\\', '\\\\').replace('"', '\\"')
L = ['-- MapPal quest targets in Forever\'s own dungeons (tools/maps/forever/fquests.py; QuestieDB Forever, GPL-3.0).',
     '-- No spots there yet (at=""): they show in the dungeon map\'s boss list.', 'local _, ns = ...', 'local DM = ns.DungeonMap', 'DM.QUESTS = DM.QUESTS or {}']
tot = 0
for m in sorted(out):
    L.append('DM.QUESTS[%d] = {' % m)
    for q in sorted(out[m], key=lambda e: (e['lv'], e['q'])):
        os_ = []
        for o in q['o']:
            parts = ['k="%s"' % o['k'], 'who="%s"' % esc(o['who'] or '?'), 'id=%d' % (o['id'] or 0), 'at=""']
            if o.get('item'): parts.append('item=%d' % o['item'])
            if o['t']: parts.append('t="%s"' % esc(o['t']))
            os_.append('{ ' + ', '.join(parts) + ' }')
        L.append('\t{ q=%d, n="%s", o={ %s } },' % (q['q'], esc(q['n']), ', '.join(os_))); tot += 1
    L.append('}')
open(sys.argv[2], 'w', newline='\n').write('\n'.join(L) + '\n')
print('quests', tot, {m: len(v) for m, v in out.items()})
