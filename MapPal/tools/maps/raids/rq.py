# keep the raid sections of a fresh DungeonQuests build, minus trash-drop objectives (raid token/idol/coin turn-ins)
import re, json
CT = json.load(open('raw.json'))['ct']
BOSS = {v[0] for v in CT.values() if v[1] == 3} | {'Onyxia', 'Ragnaros', 'Majordomo Executus', 'Nefarian', "C'Thun", 'Ouro', 'Sapphiron', "Gahz'ranka", 'High Priestess Arlokk', 'Hakkar'}
RAIDS = {249, 309, 409, 469, 509, 531, 533}
src = open('DungeonQuests.lua', encoding='utf-8').read().split('\n')
out = []; cur = None; kept = {}
for l in src:
    m = re.match(r'^DM\.QUESTS\[(\d+)\] = \{$', l)
    if m: cur = int(m.group(1)); 
    if cur in RAIDS:
        if l.startswith('\t{ q='):
            objs = re.findall(r'\{ k="[^"]*".*?(?=, \{ k=|\} \} \},?$)', l)
            good = []
            for o in objs:
                at = re.search(r'at="([^"]*)"', o)
                n = sum(int(p.split(',')[3]) for p in at.group(1).split(';')) if at else 0
                who = re.search(r'who="((?:[^"\\]|\\.)*)"', o).group(1).replace('\\', '')
                if o.startswith('{ k="loot"') and who not in BOSS: continue
                o = o.rstrip(', ')
                if not o.endswith('}'): o += ' }'
                good.append(o)
            if not good: continue
            head = l[:l.index('o={') + 3]
            l = head + ' ' + ', '.join(good) + ' } },'
            kept[cur] = kept.get(cur, 0) + 1
        out.append(l)
    if cur in RAIDS and l == '}': cur = None
txt = '\n'.join(out)
open('raidquests.lua', 'w', encoding='utf-8').write(txt + '\n')
print(kept, len(txt))
