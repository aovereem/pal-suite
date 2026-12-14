# gen_raids.py: DM.MAPS entries for the 7 classic raids (pictures rendered on the device, see tools/maps/raids/README)
import json, math, re, sys
sys.argv = ['x']
G = open('/mnt/project-files/AddOns/MapPal/tools/maps/gen_dungeons.py').read()
pre = G.split('B = {')[0].replace("d = json.load(open('/tmp/dsp10.json')); ct = d['ct']; SP = d['sp']; ENTS = d['ents']", '')
g = {}; exec(pre, g); loot = g['loot']
R = json.load(open('raids.json'))
LOOTID = {'Majordomo Executus': 12018, 'Ragnaros': 11502, 'Nefarian': 11583, 'Twin Emperors': 15276, 'Ouro': 15517, "C'Thun": 15727,
  'Sapphiron': 15989, "Gahz'ranka": 15114, 'High Priestess Arlokk': 14515}
ALSO = {'Twin Emperors': "Emperor Vek'lor", 'Bug Trio': 'Lord Kri', 'The Four Horsemen': 'Highlord Mograine', 'Nefarian': 'Lord Victor Nefarius'}
for v in R.values():
    for b in v['bosses']:
        if b['name'] in LOOTID: b['entry'] = LOOTID[b['name']]
TEX = 'Interface\\\\AddOns\\\\MapPal\\\\Maps\\\\'
J = lambda n: json.load(open('j/%s.json' % n))
def q(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
KEY_IN = '{ { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }%s, { text = "Dashed edge: a path runs underneath" } }'
def key(lava, floors):
    extra = (', { 178, 52, 22, "Lava" }' if lava else '') + (', { icon = 293773, "Way to another floor: click" }' if floors else '')
    return KEY_IN % extra
def stairs(js, page_links):
    out = []
    for s in sorted(js.get('stairs', []), key=lambda s: -s['climb']):
        if s['climb'] < 4 or s['climb'] / max(s['run'], 0.1) < 0.4: continue
        if any(math.hypot(s['x'] - o['x'], s['y'] - o['y']) < 15 for o in out): continue
        if any(math.hypot(s['x'] - l['x'], s['y'] - l['y']) < 12 for l in page_links): continue
        out.append(s)
    return ['{ "Stairs", %.1f, %.1f, "stairs", up = "%s", climb = %d }' % (s['x'], s['y'], s['dir'], round(s['climb'])) for s in out[:10]]
def bspots(mid, lo=None, hi=None, box=None):
    v = R[str(mid)]; out = []
    e = v['ent']
    def ok(x, y, z):
        if lo is not None and z < lo: return False
        if hi is not None and z >= hi: return False
        if box and not (box[0] <= x <= box[1] and box[2] <= y <= box[3]): return False
        return True
    if ok(*e): out.append('{ "Entrance", %.1f, %.1f, "door" }' % (e[0], e[1]))
    for b in v['bosses']:
        if not ok(b['x'], b['y'], b['z']): continue
        s = '{ %s, %.1f, %.1f' % (q(b['name']), b['x'], b['y'])
        lt = loot(b['entry']) if b.get('entry') else ''
        if lt: s += ', loot = ' + q(lt)
        if b['name'] in ALSO: s += ', also = ' + q(ALSO[b['name']])
        out.append(s + ' }')
    return out
def links(js, me, names):
    merged = []
    for l in sorted(js.get('plinks', []), key=lambda l: -l['n']):
        if all(math.hypot(l['x'] - g_['x'], l['y'] - g_['y']) > 30 for g_ in merged): merged.append(l)
    out = []
    for l in merged[:6]:
        up = l['to'] > me
        out.append('{ %s, %.1f, %.1f, "ramp", to = %d%s }' % (q(("Up to the " if up else "Down to the ") + names[l['to']].lower()), l['x'], l['y'], l['to'] + 1, ', up = true' if up else ''))
    return merged, out
def page(name, tex, js, spots, k, fl=None):
    f = ', floor = { %s, %s }' % fl if fl else ''
    body = ''.join('\t\t\t\t\t' + s + ',\n' for s in spots)
    return '\t\t\t{\n\t\t\t\tname = %s, tex = "%s%s", px = 1024,\n\t\t\t\ttop = %s, left = %s, ypp = %s%s,\n%s\t\t\t\tspots = {\n%s\t\t\t\t},\n\t\t\t},\n' % (
        q(name), TEX, tex, js['top'], js['left'], js['ypp'], f, ('\t\t\t\tkey = %s,\n' % k) if k else '', body)
def single(mid, tex, js, k, extra=()):
    sp = stairs(js, []) + list(extra) + bspots(mid)
    body = ''.join('\t\t\t' + s + ',\n' for s in sp)
    return '\t[%d] = {\n\t\tname = %s, tex = "%s%s", px = 1024,\n\t\ttop = %s, left = %s, ypp = %s,\n%s\t\tspots = {\n%s\t\t},\n\t},\n' % (
        mid, q(R[str(mid)]['name']), TEX, tex, js['top'], js['left'], js['ypp'], ('\t\tkey = %s,\n' % k) if k else '', body)
def floors(mid, tex, base, cut, start):
    names = ['Lower floor', 'Upper floor']; pages = []
    for k in (0, 1):
        js = J('%s%d' % (base, k)); merged, ls = links(js, k, names)
        lo, hi = (None, cut) if k == 0 else (cut, None)
        sp = stairs(js, merged) + ls + bspots(mid, lo, hi)
        pages.append(page(names[k], tex + '_' + names[k].split()[0], js, sp, key(True if mid == 469 else False, True), (lo if lo is not None else -9999, hi if hi is not None else 9999)))
    return '\t[%d] = {\n\t\tname = %s, start = %d,\n\t\tpages = {\n%s\t\t},\n\t},\n' % (mid, q(R[str(mid)]['name']), start, ''.join(pages))
L = ['\t-- 1.27.0: the classic raids (tools/maps/raids/gen_raids.py). Same look as the dungeons: game floor textures\n\t-- indoors, the game minimap around the walkable ground outdoors (Zul\'Gurub, Ruins of Ahn\'Qiraj).\n']
L.append(single(409, 'MoltenCore', J('MC'), key(True, False)))
L.append(single(249, 'OnyxiasLair', J('Ony'), key(True, False)))
L.append(floors(469, 'BlackwingLair', 'BWL', 431.5, 1))
L.append(floors(531, 'AQTemple', 'AQ40', 112, 2))
L.append(single(309, 'ZulGurub', J('ZG'), None))
fr = J('AQ20_frame'); fr = {'top': fr['top'], 'left': fr['left'], 'ypp': fr['ypp']}
L.append(single(509, 'RuinsOfAhnQiraj', fr, None))
# Naxxramas: the four wings around the hub, and the Frostwyrm Lair (reached by the hub portal)
nw, nf = J('Naxx'), J('NaxxF')
WB = (2400, 3700, -4200, -2800); FB = (3400, 3900, -5450, -4950)
p1 = stairs(nw, []) + ['{ "To Sapphiron and Kel\'Thuzad (portal)", 3012.0, -3434.0, "ramp", to = 2 }'] + bspots(533, box=WB)
p2 = stairs(nf, []) + ['{ "Back to the four wings (portal)", 3498.3, -5349.9, "ramp", to = 1, up = true }'] + bspots(533, box=FB)
L.append('\t[533] = {\n\t\tname = "Naxxramas", start = 1,\n\t\tpages = {\n%s%s\t\t},\n\t},\n' % (
    page('The four wings', 'Naxxramas', nw, p1, key(False, True)), page('Frostwyrm Lair', 'Naxxramas_Frostwyrm', nf, p2, key(False, True))))
open('maps_raids.lua', 'w').write(''.join(L))
print(''.join(L)[:3000])
