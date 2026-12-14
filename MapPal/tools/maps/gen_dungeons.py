import json, math, re, sys
from PIL import Image
U = '/mnt/user-data/uploads/AddOns/_retired/mapwork/'
d = json.load(open('/tmp/dsp10.json')); ct = d['ct']; SP = d['sp']; ENTS = d['ents']
itemq = json.load(open('/tmp/itemq.json'))
EN = {}
for line in open('/mnt/project-files/AddOns/DropPal/Enemies.lua', encoding='utf-8'):
    m = re.match(r'\[(\d+)\]="([^"]*)"', line)
    if m: EN[int(m.group(1))] = m.group(2).split('|')
def loot(entry):
    e = EN.get(entry)
    if not e or len(e) < 3: return ''
    out = []
    for part in e[2].split(','):
        p = part.split(':')
        if len(p) < 2: continue
        iid, pct = p[0], float(p[1]); quest = 'q' in p[2:]
        q = itemq.get(iid)
        if not q: continue
        qual, cls = q[0], q[2]
        if quest or (qual >= 2 and pct >= 1 and cls in (2, 4)) or (qual >= 3 and pct >= 1):
            out.append('%s:%s%s' % (iid, ('%g' % round(pct, 2)), ':q' if quest else ''))
    return ','.join(out[:14])
B = {
 34: ["Targorr the Dread", "Kam Deepfury", "Hamhock", "Bazil Thredd", "Dextren Ward", "Bruegal Ironknuckle"],
 43: ["Lady Anacondra", "Lord Cobrahn", "Kresh", "Lord Pythas", "Skum", "Lord Serpentis", "Verdan the Everliving", "Mutanus the Devourer", "Deviate Faerie Dragon", "Disciple of Naralex"],
 48: ["Ghamoo-ra", "Lady Sarevess", "Gelihast", "Lorgus Jett", "Baron Aquanis", "Twilight Lord Kelris", "Old Serra'kis", "Aku'mai"],
 36: ["Rhahk'Zor", "Miner Johnson", "Sneed's Shredder", "Gilnid", "Mr. Smite", "Captain Greenskin", "Edwin VanCleef", "Cookie"],
 33: ["Rethilgore", "Razorclaw the Butcher", "Baron Silverlaine", "Commander Springvale", "Odo the Blindwatcher", "Fenrus the Devourer", "Wolf Master Nandos", "Archmage Arugal", "Deathsworn Captain"],
 47: ["Aggem Thorncurse", "Death Speaker Jargba", "Overlord Ramtusk", "Agathelos the Raging", "Charlga Razorflank", "Roogug", "Blind Hunter", "Earthcaller Halmgar", "Willix the Importer"],
 129: ["Tuten'kash", "Mordresh Fire Eye", "Glutton", "Ragglesnout", "Amnennar the Coldbringer", "Plaguemaw the Rotting", "Lady Falther'ess"],
 90: ["Grubbis", "Viscous Fallout", "Electrocutioner 6000", "Crowd Pummeler 9-60", "Mekgineer Thermaplugg", "Dark Iron Ambassador", "Emi Shortfuse"],
 70: ["Revelosh", "Baelog", "Ironaya", "Obsidian Sentinel", "Ancient Stone Keeper", "Galgann Firehammer", "Grimlok", "Archaedas"],
 349: ["Noxxion", "Razorlash", "Lord Vyletongue", "Celebras the Cursed", "Landslide", "Tinkerer Gizlock", "Rotgrip", "Princess Theradras", "Meshlok the Harvester"],
 289: ["Kirtonos the Herald", "Jandice Barov", "Rattlegore", "Marduk Blackpool", "Vectus", "Ras Frostwhisper", "Instructor Malicia", "Doctor Theolen Krastinov", "Lorekeeper Polkelt", "The Ravenian", "Lord Alexei Barov", "Lady Illucia Barov", "Darkmaster Gandling"],
 109: ["Atal'alarion", "Dreamscythe", "Weaver", "Jammal'an the Prophet", "Ogom the Wretched", "Morphaz", "Hazzas", "Avatar of Hakkar", "Shade of Eranikus", "Zolo", "Gasher", "Loro", "Hukku", "Zul'Lor", "Mijan", "Spawn of Hakkar"],
 230: ["Lord Roccor", "High Interrogator Gerstahn", "Houndmaster Grebmar", "Bael'Gar", "Lord Incendius", "Fineous Darkvire", "General Angerforge", "Golem Lord Argelmach", "Hurley Blackbreath", "Phalanx", "Plugger Spazzring", "Ribbly Screwspigot", "Ambassador Flamelash", "Magmus", "Emperor Dagran Thaurissan", "Princess Moira Bronzebeard", "Pyromancer Loregrain", "Warder Stilgiss", "Verek", "Doom'rel", "Watchman Doomgrip", "Panzor the Invincible"],
 229: ["Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone", "Mother Smolderweb", "Urok Doomhowl", "Quartermaster Zigris", "Halycon", "Gizrul the Slavener", "Overlord Wyrmthalak", "Spirestone Butcher", "Bannok Grimaxe", "Burning Felguard", "Ghok Bashguud", "Crystal Fang", "Spirestone Battle Lord", "Spirestone Lord Magus", "Pyroguard Emberseer", "Solakar Flamewreath", "Warchief Rend Blackhand", "The Beast", "General Drakkisath", "Jed Runewatcher", "Goraluk Anvilcrack"],
 429: ["Pusillin", "Zevrim Thornhoof", "Hydrospawn", "Lethtendris", "Alzzin the Wildshaper", "Old Ironbark", "Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Immol'thar", "Prince Tortheldrin", "Tsu'zee", "Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "King Gordok"],
}
ALSO = {"Baelog": "Baelog, Eric and Olaf", "Lord Alexei Barov": None}
ENTNAME = {'Gnomeregan Train Depot Entrance': 'Train Depot entrance', 'Uldaman Exit': 'Back entrance',
  'Maraudon Orange - Entering': 'Orange crystal entrance', 'Maraudon Purple - Entering': 'Purple crystal entrance',
  'Dire Maul East - Entering': 'East entrance', 'Dire Maul East - Entering Back Door': 'East back door (Lariss Pavilion)',
  'Dire Maul West - Entering': 'West entrance', 'Dire Maul West - Entering Side Door': 'West side door', 'Dire Maul North - Entering': 'North entrance'}
SKIPENT = {'Dire Maul'}
def bosses(mid):
    names = {}
    for e, s in ct.items():
        names.setdefault(s[0], []).append((int(e), s[1]))
    out = []
    spawns = SP[str(mid)]
    for nm in B[mid]:
        ids = [e for e, r in names.get(nm, [])]
        hit = [s for s in spawns if s[0] in ids]
        if not hit: print('  missing', mid, nm, file=sys.stderr); continue
        e = hit[0][0]; rank = ct[str(e)][1]
        out.append({'name': ALSO.get(nm) or nm, 'x': hit[0][1], 'y': hit[0][2], 'z': hit[0][3], 'loot': loot(e), 'rare': rank in (2, 4)})
    for nm, x, y, z in ENTS[str(mid)]:
        if nm in SKIPENT: continue
        out.insert(0, {'name': ENTNAME.get(nm, 'Entrance'), 'x': x, 'y': y, 'z': z, 'door': True})
    return out
def has(path, rgb):
    im = Image.open(path).convert('RGB').resize((256, 256), Image.NEAREST)
    return sum(1 for p in im.getdata() if abs(p[0]-rgb[0]) < 6 and abs(p[1]-rgb[1]) < 6 and abs(p[2]-rgb[2]) < 6) > 8
def key(paths, floors):
    k = ['{ 226, 196, 140, "Lighter: higher up" }', '{ 120, 84, 48, "Darker: lower down" }']
    if any(has(p, (178, 52, 22)) for p in paths): k.append('{ 178, 52, 22, "Lava" }')
    if any(has(p, (46, 92, 128)) for p in paths): k.append('{ 46, 92, 128, "Deep water: swim" }')
    if any(has(p, (86, 130, 40)) for p in paths): k.append('{ 86, 130, 40, "Slime" }')
    if floors: k.append('{ icon = 293773, "Way to another floor: click" }')
    k.append('{ text = "Dashed edge: a path runs underneath" }')
    return '{ ' + ', '.join(k) + ' }'
def q(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
def spot(b, extra=''):
    s = '{ %s, %.1f, %.1f' % (q(b['name']), b['x'], b['y'])
    if b.get('door'): s += ', "door"'
    if b.get('loot'): s += ', loot = ' + q(b['loot'])
    if b.get('rare'): s += ', rare = true'
    return s + extra + ' }'
def inimg(m, b):
    u = (m['left'] - b['y']) / m['ypp'] / 1024; v = (m['top'] - b['x']) / m['ypp'] / 1024
    return 0 <= u <= 1 and 0 <= v <= 1
SINGLE = [
 (34, "The Stockade", "D_Stockade", "Stockade", 274.391, 155.198, 0.30127),
 (43, "Wailing Caverns", "D_WC", "WailingCaverns", 357.93, 543.0, 0.895752),
 (48, "Blackfathom Deeps", "D_BFD", "BlackfathomDeeps", -23.218, 429.132, 0.896484),
 (36, "The Deadmines", "D_Deadmines", "Deadmines", 186.833, -338.417, 0.609375),
 (47, "Razorfen Kraul", "D_RFK", "RazorfenKraul", 2402.891, 2040.673, 0.63208),
 (129, "Razorfen Downs", "D_RFD", "RazorfenDowns", 2714.792, 1125.11, 0.487061),
 (70, "Uldaman", "D_Uldaman", "Uldaman", 188.805, 531.293, 0.547119),
 (349, "Maraudon", "D_Maraudon", "Maraudon", 1173.138, 493.126, 1.305176),
 (230, "Blackrock Depths", "D_BRD", "BlackrockDepths", 1490.672, 327.352, 1.208984),
]
FL3 = ["Lower floor", "Middle floor", "Upper floor"]
PAGED = [  # id, name, [(wingName or None, src prefix, file prefix, cuts, crop, zones)]
 (289, "Scholomance", [(None, "P_Scholo", "Scholomance", [77.2, 108.2], None, [])]),
 (109, "Sunken Temple", [(None, "P_ST", "SunkenTemple", [-108.8, -68.8], None, [])]),
 (90, "Gnomeregan", [(None, "P_Gnomer", "Gnomeregan", [-273, -187], None, [])]),
 (33, "Shadowfang Keep", [(None, "P_SFK", "ShadowfangKeep", [89.8, 137.8], None, [])]),
 (229, "Blackrock Spire", [(None, "P_BRS", "BlackrockSpire", [-6.2, 77.8], None, [])]),
 (429, "Dire Maul", [("East", "P_DME", "DireMaul_East", [-15], (-350, 380, -900, -150), ["Warpwood Quarter"]),
                     ("North", "D_DMN", "DireMaul_North", [], (230, 960, -150, 660), ["Gordok Commons", "Halls of Destruction"]),
                     ("West", "P_DMW", "DireMaul_West", [-1.5], (-350, 230, 130, 960), ["Capital Gardens", "Court of the Highborne", "Prison of Immol'thar"])]),
]
TEX = 'Interface\\\\AddOns\\\\MapPal\\\\Maps\\\\'
lua = []; copies = []; checks = []
def emit_spots(sp, ind):
    return ''.join(ind + s + ',\n' for s in sp)
for mid, name, src, f, top, left, ypp in SINGLE:
    m = {'top': top, 'left': left, 'ypp': ypp}
    bs = bosses(mid); sp = []
    for b in bs:
        if inimg(m, b): sp.append(spot(b))
        else: print('  OUTSIDE', name, b['name'], file=sys.stderr)
    lua.append('\t[%d] = {\n\t\tname = %s, tex = "%s%s", px = 1024,\n\t\ttop = %s, left = %s, ypp = %s,\n\t\tkey = %s,\n\t\tspots = {\n%s\t\t},\n\t},\n' % (
        mid, q(name), TEX, f, top, left, ypp, key([U + src + '.tga'], False), emit_spots(sp, '\t\t\t')))
    copies.append((src, f)); checks.append((name, len(sp)))
for mid, name, wings in PAGED:
    bs = bosses(mid); pages = []; start = None
    # pages: wings in order, floors high to low
    plan = []
    for wing, src, f, cuts, crop, zones in wings:
        nf = len(cuts) + 1
        for k in range(nf - 1, -1, -1):
            plan.append((wing, src, f, cuts, crop, zones, k, nf))
    def pidx(wing, k):
        for i, p in enumerate(plan):
            if p[0] == wing and p[6] == k: return i + 1
    for i, (wing, src, f, cuts, crop, zones, k, nf) in enumerate(plan):
        js = json.load(open(U + (src + str(k) if nf > 1 else src) + '.json'))
        m = {'top': js['top'], 'left': js['left'], 'ypp': js['ypp']}
        lo = cuts[k - 1] if k > 0 else None; hi = cuts[k] if k < nf - 1 else None
        fl = (["Lower", "Upper"] if nf == 2 else FL3)[k] if nf > 1 else None
        if nf == 2: fl = fl + " floor"
        pname = (wing + (", " + fl.lower() if fl else "")) if wing else fl
        fname = f + (("_" + fl.split()[0]) if fl else "")
        sp = []
        for b in bs:
            if crop and not (crop[0] <= b['x'] <= crop[1] and crop[2] <= b['y'] <= crop[3]): continue
            if lo is not None and b['z'] < lo: continue
            if hi is not None and b['z'] >= hi: continue
            if not inimg(m, b): print('  OUTSIDE', name, pname, b['name'], file=sys.stderr); continue
            sp.append(spot(b))
            if b.get('door') and start is None: start = i + 1
        # ways to the other floors
        merged = []
        for l in sorted(js.get('plinks', []), key=lambda l: -l['n']):
            if all(math.hypot(l['x'] - g['x'], l['y'] - g['y']) > 30 for g in merged): merged.append(l)
        for l in merged[:6]:
            to = l['to']; up = to > k
            tname = (["Lower", "Upper"] if nf == 2 else FL3)[to] + (" floor" if nf == 2 else "")
            sp.append('{ %s, %.1f, %.1f, "ramp", to = %d%s }' % (q(("Up to the " if up else "Down to the ") + tname.lower()), l['x'], l['y'], pidx(wing, to), ', up = true' if up else ''))
        fl_ = ''
        if lo is not None or hi is not None: fl_ = ', floor = { %s, %s }' % (lo if lo is not None else -9999, hi if hi is not None else 9999)
        zs = ', zones = { %s }' % ', '.join(q(z) for z in zones) if zones else ''
        pages.append('\t\t\t{\n\t\t\t\tname = %s, tex = "%s%s", px = 1024,\n\t\t\t\ttop = %s, left = %s, ypp = %s%s%s,\n\t\t\t\tkey = %s,\n\t\t\t\tspots = {\n%s\t\t\t\t},\n\t\t\t},\n' % (
            q(pname), TEX, fname, m['top'], m['left'], m['ypp'], fl_, zs, key([U + (src + str(k) if nf > 1 else src) + '.tga'], nf > 1), emit_spots(sp, '\t\t\t\t\t')))
        copies.append(((src + str(k) if nf > 1 else src), fname)); checks.append((name + ': ' + pname, len(sp)))
    lua.append('\t[%d] = {\n\t\tname = %s, start = %d,\n\t\tpages = {\n%s\t\t},\n\t},\n' % (mid, q(name), start or 1, ''.join(pages)))
open('/tmp/gen/maps.lua', 'w').write(''.join(lua))
json.dump(copies, open('/tmp/gen/copies.json', 'w'))
for c in checks: print(c)
