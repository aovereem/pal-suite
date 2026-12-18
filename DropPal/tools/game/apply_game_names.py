# Puts the game's own item names (game_names.tsv, from WoW Forever's ItemSparse table) over DropPal's
# ItemNames.lua: the game's name wins where it has one (Forever renamed e.g. Elixir of Fortitude to
# Elixir of Lesser Fortitude) and fills names the old sources lacked. Run after tools/build_names.py.
# The game files only hold about 60% of item rows (the rest come from the server), so this is a top-up.
# Usage: python3 -I apply_game_names.py game_names.tsv ../../ItemNames.lua
import re, sys
tsv, path = sys.argv[1:3]
game = {}
for line in open(tsv, encoding='utf-8'):
    if line.startswith('#') or '\t' not in line: continue
    i, n = line.rstrip('\n').split('\t', 1)
    game[int(i)] = n
src = open(path, encoding='utf-8').read()
head, body = src.split('ns.itemNames = {\n', 1)
body = body.rsplit('}', 1)[0]
names = {int(i): n for i, n in re.findall(r'^\[(\d+)\]="((?:[^"\\]|\\.)*)",$', body, re.M)}
def esc(s): return s.replace('\\', '\\\\').replace('"', '\\"').replace('|', '/')
changed = sum(1 for i, n in game.items() if names.get(i) != esc(n))
for i, n in game.items(): names[i] = esc(n)
if 'own item table' not in head:
    head = head.replace('-- Item names:', "-- Item names: WoW Forever's own item table where it has them (tools/game); otherwise", 1)
out = head + 'ns.itemNames = {\n' + ''.join('[%d]="%s",\n' % (i, names[i]) for i in sorted(names)) + '}\n'
open(path, 'w', encoding='utf-8', newline='\n').write(out)
print(changed, 'names from the game,', len(names), 'in all')
