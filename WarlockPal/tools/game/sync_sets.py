# Keeps SetData.lua in step with WoW Forever's own item-set tables (sets.tsv, see fetch_sets.js):
#  - each set's pieces = the game's ItemSet list
#  - each bonus gets spell = <the game's bonus spell id> (same threshold, in order)
#  - plain stat bonuses (spell power, crit, hit, mp5, pen, stamina, intellect, spirit) are checked against
#    the game's numbers and fixed (also = <spell> marks a second game bonus folded into the same line); effect estimates (est = true) are ours and are left alone.
# Usage: python3 -I sync_sets.py sets.tsv ../../SetData.lua
import re, sys
tsv, path = sys.argv[1:3]
sets, bonus, eff = {}, {}, {}
for line in open(tsv, encoding='utf-8').read().splitlines():
    f = line.split('\t')
    if f[0] == 'set': sets[int(f[1])] = [int(x) for x in f[3].split(',')]
    elif f[0] == 'bonus': bonus.setdefault(int(f[1]), []).append((int(f[2]), int(f[3])))
    elif f[0] == 'effect': eff[int(f[1])] = re.findall(r'e(\d+)a(\d+)m(-?\d+)=(-?[\d.]+)', f[2])

def plain(spell):
    """the stats the game's bonus spell gives, in SetData units"""
    out = {}
    for e, a, m, v in eff.get(spell, []):
        a, m, v = int(a), int(m), float(v)
        if a == 13 and m & 126 == 126: out['sp'] = v                    # damage done, all magic schools
        elif a == 57: out['crit'] = v                                   # spell crit %
        elif a == 55: out['hit'] = v                                    # spell hit %
        elif a == 189 and m & 224: out['hit'] = v / 10                  # hit rating, shown as rating/10 %
        elif a == 85 and m == 0: out['mp5'] = v                         # mana per 5
        elif a == 123: out['pen'] = -v                                  # target resistance
        elif a == 29: out[{2: 'stam', 3: 'int', 4: 'spirit'}.get(m, '?')] = v
    out.pop('?', None)
    return {k: (int(v) if v == int(v) else v) for k, v in out.items()}

src = open(path, encoding='utf-8').read()
changes = []
def fix_set(m):
    sid, body = int(m.group(1)), m.group(0)
    if sid in sets:
        new = '{ ' + ', '.join(map(str, sets[sid])) + ' }'
        old = re.search(r'pieces = (\{[^}]*\})', body).group(1)
        if old != new: changes.append('%d pieces %s -> %s' % (sid, old, new))
        body = body.replace('pieces = ' + old, 'pieces = ' + new, 1)
    game = sorted(bonus.get(sid, []))
    used = set()
    def fix_bonus(b):
        line = b.group(0)
        n = int(b.group(1))
        cand = [g for g in game if g[0] == n and g not in used]
        if not cand: changes.append('%d: %d-piece bonus not in the game' % (sid, n)); return line
        # several bonuses at one count: take the one whose plain stats match ours, else the first
        ours = re.search(r's = \{([^}]*)\}', line).group(1)
        pick = next((g for g in cand if plain(g[1]) and all(k in ours for k in plain(g[1]))), cand[0])
        used.add(pick)
        for extra in re.findall(r'also = (\d+)', line):   # a second game bonus at this count, folded into our text
            used.update(g for g in cand if g[1] == int(extra))
        line = re.sub(r', spell = \d+', '', line)
        line = line.replace('{ n = %d,' % n, '{ n = %d, spell = %d,' % (n, pick[1]), 1)
        if 'est = true' not in line:
            want = plain(pick[1])
            have = dict((k, float(v)) for k, v in re.findall(r'(\w+) = ([\d.]+)', ours))
            for k, v in want.items():
                if k in ('stam', 'sp', 'crit', 'hit', 'mp5', 'pen', 'int', 'spirit') and have.get(k) != v and (k in have or not have):
                    changes.append('%d %d-piece %s %s -> %s' % (sid, n, k, have.get(k), v))
                    if k in have: line = re.sub(r'\b%s = [\d.]+' % k, '%s = %s' % (k, v), line, 1)
        return line
    body = re.sub(r'\{ n = (\d+),[^\n]*', fix_bonus, body)
    for g in game:
        if g not in used: changes.append('%d: game has a %d-piece bonus (spell %d) we do not list' % (sid, g[0], g[1]))
    return body
src = re.sub(r'\{ id = (\d+), name = .*?\n\t\} \},', fix_set, src, flags=re.S)
open(path, 'w', encoding='utf-8', newline='\n').write(src)
print('\n'.join(changes) or 'no changes')
