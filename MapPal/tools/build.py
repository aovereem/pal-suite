# Builds MapPal's Data.lua (service NPCs, rares, mailboxes) from a QuestieDB clone.
# Usage: python3 -I build.py <QuestieDB repo> <out Data.lua> <date>
# Only parses Lua table literals (luaparse.py); never runs QuestieDB code.
import sys, re, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import luaparse
from luaparse import parse_table_at, make_env
R, OUT, DATE = sys.argv[1], sys.argv[2], sys.argv[3]
def rd(p): return open(R + '/' + p, encoding='utf-8').read()
def keys_of(src, name):
    m = re.search(r'QuestieDB\.%s\s*=\s*\{(.*?)\n\}' % name, src, re.S)
    return {k: int(v) for k, v in re.findall(r"\['(\w+)'\]\s*=\s*(\d+)", m.group(1))}
def load_raw(path, var):
    src = rd(path); keys = keys_of(src, var + 'Keys')
    m = re.search(r'QuestieDB\.%sData\s*=\s*\[(=*)\[' % var, src)
    eq = m.group(1); start = m.end(); end = src.index(']' + eq + ']', start)
    inner = src[start:end]; i = inner.index('{')
    return keys, parse_table_at(inner, i, make_env(keys, 0))
def fn_return(path, fname, keys):
    src = rd(path); m = re.search(r'function\s+\w+:%s\(\)' % fname, src)
    if not m: raise SystemExit('no fn %s in %s' % (fname, path))
    j = src.index('return {', m.end())
    return parse_table_at(src, j + len('return '), make_env(keys, 0))
def apply(db, t, only):
    for id_, f in t.items():
        if not isinstance(f, dict): continue
        e = db.setdefault(id_, {})
        for k, v in f.items():
            if isinstance(k, int) and k in only: e[k] = v
C = 'src/corrections/Forever/'
luaparse.ZONES.update({k: int(v) for k, v in re.findall(r'^\s*([A-Z][A-Z0-9_]*)\s*=\s*(\d+)', rd('src/corrections/enum/zones.lua'), re.M)})
# areaID -> uiMapID
AMAP = {}
for a, m in re.findall(r'\[(\d+)\]\s*=\s*(\d+),', rd('support/Forever/Zones/areaIdToUiMapId.lua')):
    a, m = int(a), int(m)
    if m and a not in AMAP: AMAP[a] = m
nk, npcs = load_raw('data/Forever/foreverNpcDB.lua', 'npc')
for path in ['legacy/classicNPCFixes.lua', 'generated/foreverBaseNpc.lua', 'traces/foreverNpcTraces.lua', 'foreverNPCFixes.lua']:
    try: apply(npcs, fn_return(C + path, 'Load', nk), {1, 4, 5, 6, 7, 9, 13, 14, 15})
    except (SystemExit, ValueError) as ex: print('skip', path, ex, file=sys.stderr)
ok_, objs = load_raw('data/Forever/foreverObjectDB.lua', 'object')
for path in ['legacy/classicObjectFixes.lua', 'generated/foreverBaseObject.lua', 'traces/foreverObjectTraces.lua', 'foreverObjectFixes.lua']:
    try: apply(objs, fn_return(C + path, 'Load', ok_), {1, 4})
    except (SystemExit, ValueError) as ex: print('skip', path, ex, file=sys.stderr)

# MapPal categories (bits)
FLIGHT, INN, REPAIR, VENDOR, CTRAIN, PTRAIN, BANK, AUCTION, STABLE, SPIRIT, BATTLE, GUILD, MAIL, RARE = [1 << i for i in range(14)]
CLASSES = ['Warrior', 'Paladin', 'Hunter', 'Rogue', 'Priest', 'Shaman', 'Mage', 'Warlock', 'Druid']
def cats(flags, sub, rank):
    c = 0
    if flags & 8: c |= FLIGHT
    if flags & 128: c |= INN
    if flags & 16384: c |= REPAIR
    elif flags & 4: c |= VENDOR
    if flags & 16:
        cls = next((k for k in CLASSES if sub and k.lower() in sub.lower()), None)
        c |= CTRAIN if cls else PTRAIN
    if flags & 256: c |= BANK
    if flags & 4096: c |= AUCTION
    if flags & 8192: c |= STABLE
    if flags & (32 | 64): c |= SPIRIT
    if flags & 2048: c |= BATTLE
    if flags & (512 | 1024): c |= GUILD
    if rank in (2, 4): c |= RARE
    return c
def spots(sp, limit):
    out = []
    if not isinstance(sp, dict): return out
    for z, pts in sp.items():
        m = AMAP.get(z)
        if not m or not isinstance(pts, dict): continue
        n = 0
        for p in pts.values():
            if isinstance(p, dict) and isinstance(p.get(1), (int, float)) and p[1] >= 0 and isinstance(p.get(2), (int, float)) and p[2] >= 0:
                out += [m, round(p[1], 1), round(p[2], 1)]; n += 1
                if n >= limit: break
    return out
def q(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
lines = []; counts = {}
for i in sorted(k for k in npcs if isinstance(k, int)):
    e = npcs[i]
    if not isinstance(e, dict) or not isinstance(e.get(1), str): continue
    flags = e.get(15) if isinstance(e.get(15), int) else 0
    sub = e.get(14) if isinstance(e.get(14), str) else ''
    rank = e.get(6) if isinstance(e.get(6), int) else 0
    fr = e.get(13) if isinstance(e.get(13), str) else ''
    c = cats(flags, sub, rank)
    if not c: continue
    if not (c & RARE) and not fr: continue  # hostile service NPCs: skip
    if 'GM' in e[1] or 'UNUSED' in e[1].upper() or e[1].startswith('['): continue
    at = spots(e.get(7), 6 if c & RARE else 3)
    if not at: continue
    lv = ''
    if c & RARE:
        lo, hi = e.get(4), e.get(5)
        lv = '%s-%s' % (lo, hi) if lo != hi else str(lo)
    for b in range(14):
        if c & (1 << b): counts[b] = counts.get(b, 0) + 1
    lines.append('[%d]={%s,%s,%d,%s,%s,{%s}},' % (i, q(e[1]), q(sub), c, q(fr), q(lv), ','.join(str(x) for x in at)))
mail = []
for i, e in objs.items():
    if isinstance(e, dict) and e.get(1) == 'Mailbox':
        at = spots(e.get(4), 50)
        for k in range(0, len(at), 3): mail.append('%d,%s,%s' % tuple(at[k:k + 3]))
with open(OUT, 'w', encoding='utf-8', newline='\n') as f:
    f.write('-- Generated by tools/build.py (Forever, %s). Do not edit. Source data: Questie database (GPL-3.0).\n' % DATE)
    f.write('-- npcs: [id] = { name, title, categories (bits, see Layers.lua), friendly to ("A","H","AH",""), rare level, {uiMapID, x, y, ...} }\n')
    f.write('local _, ns = ...\nns.BUILT = %s\nns.npcs = {\n' % q(DATE))
    f.write('\n'.join(lines))
    f.write('\n}\n-- mailboxes: uiMapID, x, y, ...\nns.mail = {%s}\n' % ','.join(mail))
print('npcs', len(lines), 'mailboxes', len(mail), 'per category', counts, file=sys.stderr)
