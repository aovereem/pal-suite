# Minimal parser for pfQuest-style Lua data files: `pfDB[..][..] = { ... }`.
# Never executes the file; only reads literals.
import re
TOK = re.compile(r'\s+|--[^\n]*|(\[\[.*?\]\])|("(?:\\.|[^"\\])*")|(-?\d+(?:\.\d+)?(?:[eE]-?\d+)?)|([A-Za-z_][A-Za-z0-9_]*)|(.)', re.S)
def tokens(s):
    for m in TOK.finditer(s):
        if m.group(1): yield ('s', m.group(1)[2:-2])
        elif m.group(2): yield ('s', bytes(m.group(2)[1:-1], 'utf-8').decode('unicode_escape').encode('latin-1').decode('utf-8', 'replace'))
        elif m.group(3): yield ('n', float(m.group(3)) if ('.' in m.group(3) or 'e' in m.group(3).lower()) else int(m.group(3)))
        elif m.group(4): yield ('id', m.group(4))
        elif m.group(5): yield ('p', m.group(5))
def parse_value(it, t):
    k, v = t
    if k in ('s', 'n'): return v
    if k == 'id': return {'true': True, 'false': False, 'nil': None}.get(v, v)
    if t == ('p', '{'): return parse_table(it)
    raise ValueError(t)
def parse_table(it):
    d = {}; arr = []
    while True:
        t = next(it)
        if t == ('p', '}'): break
        if t in (('p', ','), ('p', ';')): continue
        if t == ('p', '['):
            key = parse_value(it, next(it)); assert next(it) == ('p', ']'); assert next(it) == ('p', '=')
            d[key] = parse_value(it, next(it))
        else:
            t2 = None
            if t[0] == 'id':
                t2 = next(it)
                if t2 == ('p', '='):
                    d[t[1]] = parse_value(it, next(it)); continue
            arr.append(parse_value(it, t))
            if t2 == ('p', '}'): break
    for i, v in enumerate(arr): d[i + 1] = v
    return d
def load(path):
    s = open(path, encoding='utf-8', errors='replace').read()
    i = s.index('{')
    it = tokens(s[i + 1:])
    return parse_table(it)
