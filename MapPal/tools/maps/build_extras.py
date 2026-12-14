# build_extras.py <classic-db full.sql> <QuestieDB dir> <DungeonMap.lua> <out.lua>
# Rare spawns (Questie rank 2/4 creatures with few spawns, not already a boss spot) and chests (gameobject type 3 named like a chest)
import sys, re, json, math
sql, qdb, dmlua, out = sys.argv[1:5]
s = open(sql, encoding='latin1').read()
ids = sorted(set(int(v) for v in re.findall(r'^\t\[(\d+)\] = \{', open(dmlua).read(), re.M)))
lua = open(dmlua).read()
spotnames = set(re.findall(r'\{ "([^"]+)", -?\d', lua))
q = open(qdb + '/data/Classic/classicNpcDB.lua', encoding='utf8').read()
rank, lvl = {}, {}
for m in re.finditer(r"^\[(\d+)\] = \{'((?:[^'\\]|\\.)*)',\d+,\d+,(\d+),(\d+),(\d+),", q, re.M):
    rank[int(m[1])] = (m[2].replace("\\'", "'"), int(m[5])); lvl[int(m[1])] = (int(m[3]), int(m[4]))
spawns = {}
for g in re.finditer(r"INSERT INTO `creature` VALUES (.*?);\n", s, re.S):
    for r in re.finditer(r"\((\d+),(\d+),(\d+),\d+,([-\d.]+),([-\d.]+),([-\d.]+)", g.group(1)):
        spawns.setdefault(int(r[2]), []).append((int(r[3]), float(r[4]), float(r[5]), float(r[6])))
gnames = {}
m = re.search(r"INSERT INTO `gameobject_template` VALUES (.*?);\n", s, re.S)
for t in re.finditer(r"\((\d+),(\d+),(\d+),'((?:[^'\\]|\\.)*)'", m.group(1)): gnames[int(t[1])] = (t[4].replace("\\'", "'"), int(t[2]))
CHEST = re.compile(r'chest|strongbox|footlocker|coffer|trunk|cache|lockbox', re.I)
NOT = re.compile(r'quest|^doodad', re.I)
chests = {}
for g in re.finditer(r"INSERT INTO `gameobject` VALUES (.*?);\n", s, re.S):
    for r in re.finditer(r"\((\d+),(\d+),(\d+),\d+,([-\d.]+),([-\d.]+),([-\d.]+)", g.group(1)):
        mp = int(r[3])
        if mp not in ids: continue
        nm, typ = gnames.get(int(r[2]), ('', 0))
        if typ == 3 and CHEST.search(nm) and not NOT.search(nm):
            chests.setdefault(mp, []).append((nm, float(r[4]), float(r[5]), float(r[6])))
def merge(pts, d=10):
    outp = []
    for p in pts:
        for o in outp:
            if o[0] == p[0] and math.dist(o[1:4], p[1:4]) < d: o[4] += 1; break
        else: outp.append([p[0], p[1], p[2], p[3], 1])
    return outp
L = ['-- MapPal dungeon extras, made by tools/maps/build_extras.py from CMaNGOS classic-db spawns + QuestieDB ranks.',
     '-- RARES[id] = { {name, x, y, z, level} }: rare spawns (they may not be up). CHESTS[id] = { {name, x, y, z, spots} }: places a chest can spawn.',
     'local _, ns = ...', 'local DM = ns.DungeonMap', 'DM.RARES = DM.RARES or {}', 'DM.CHESTS = DM.CHESTS or {}']
tot = [0, 0]
for mp in sorted(ids):
    rr = []
    for cid, sp in spawns.items():
        if cid not in rank: continue
        nm, rk = rank[cid]
        here = [p for p in sp if p[0] == mp]
        if rk not in (2, 4) or not here or len(here) > 3 or nm in spotnames: continue
        if any(n in spotnames for n in [nm]) : continue
        for p in merge([(nm,) + p[1:] for p in here], 25):
            rr.append((nm, p[1], p[2], p[3], lvl[cid][1]))
    rr.sort()
    cc = sorted(merge(chests.get(mp, []), 6))
    if not rr and not cc: continue
    if rr:
        L.append('DM.RARES[%d] = {' % mp)
        for r in rr: L.append('\t{ "%s", %.1f, %.1f, %.1f, %d },' % (r[0].replace('"', ''), r[1], r[2], r[3], r[4])); tot[0] += 1
        L.append('}')
    if cc:
        L.append('DM.CHESTS[%d] = {' % mp)
        for c in cc: L.append('\t{ "%s", %.1f, %.1f, %.1f, %d },' % (c[0].replace('"', ''), c[1], c[2], c[3], c[4])); tot[1] += 1
        L.append('}')
open(out, 'w', newline='\n').write('\n'.join(L) + '\n')
print('rares', tot[0], 'chests', tot[1])
