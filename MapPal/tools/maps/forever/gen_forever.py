# gen_forever.py: Forever's own dungeons/raids -> unplaced boss lists (bosses = {...}) in DungeonMap.lua MAPS entries.
# enc.json: the game's DungeonEncounter table (wago.tools, build 1.60.1.71346): order + names.
# wh.json: Wowhead /forever zone pages: npc id, classification (2 = rare), loot (blue+ items only that boss drops).
import json, re, sys, os
os.chdir(os.path.dirname(os.path.abspath(__file__)))
enc = json.load(open('enc.json')); wh = json.load(open('wh.json'))
SAME = {"Infurnus": "Magmatus", "Overseer Mugg": "Overlord Mugg", "Handler Ashka": "War Handler Ashka", "Deathless Guardians": "Deathless Marrow"}
def lua_s(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
out = {}
for iid in sorted(set(enc) | set(wh), key=int):
    W = {w[1]: w for w in wh.get(iid, [])}
    used, rows = set(), []
    for order, name in sorted(enc.get(iid, [])):
        w = W.get(name) or W.get(SAME.get(name, ''))
        label = name if not w or w[1] == name else name + " / " + w[1]
        if w: used.add(w[1])
        rows.append(dict(n=label, npc=w and w[0], loot=w and w[3]))
    for w in wh.get(iid, []):
        if w[1] in used or w[2] == 0: continue  # 0 = an ordinary mob that happens to drop one blue
        rows.append(dict(n=w[1], npc=w[0], loot=w[3], rare=w[2] == 2, extra=w[2] != 2 and iid in enc))
    out[iid] = rows
lines = {}
for iid, rows in out.items():
    L = ["\t\tbosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)"]
    for r in rows:
        f = [lua_s(r['n'])]
        if r['npc']: f.append("npc = %d" % r['npc'])
        if r['loot']: f.append('loot = "' + ",".join(x + ":-1" for x in r['loot'].split()) + '"')
        if r.get('rare'): f.append("rare = true")
        if r.get('extra'): f.append("extra = true")
        L.append("\t\t\t{ " + ", ".join(f) + " },")
    L.append("\t\t},")
    if iid not in enc: L.append("\t\tbossOrder = false, -- the game has no boss list for it: Wowhead's, in no set order")
    lines[iid] = "\n".join(L)
if len(sys.argv) > 1:
    p = sys.argv[1]; s = open(p).read()
    s = re.sub(r"\n\t\tbosses = \{ -- spots on the map not known yet.*?\n\t\t\},", "", s, flags=re.S)
    s = re.sub(r"\n\t\tbossOrder = false,[^\n]*", "", s)
    done = []
    for iid, block in lines.items():
        m = re.search(r"\n\t\[%s\] = \{\n(\t\tname = [^\n]*\n)" % iid, s)
        if not m: continue
        s = s[:m.end()] + block + "\n" + s[m.end():]
        done.append(iid)
    open(p, 'w').write(s)
    print("put in", done, "no map:", [i for i in lines if i not in done])
else:
    for iid, b in lines.items(): print(iid); print(b)
