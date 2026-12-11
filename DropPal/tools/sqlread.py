# Reads selected tables from a mysqldump without running anything.
import re
def columns(sql, table):
    i = sql.index('CREATE TABLE `%s`' % table)
    j = sql.index(') ENGINE', i)
    return re.findall(r'^\s*`(\w+)`', sql[i:j], re.M)[0:]
def rows(sql, table):
    cols = columns(sql, table)
    pre = 'INSERT INTO `%s` VALUES ' % table
    pos = 0
    while True:
        i = sql.find(pre, pos)
        if i < 0: break
        k = i + len(pre); n = len(sql)
        while k < n and sql[k] == '(':
            k += 1; vals = []; cur = []
            while True:
                c = sql[k]
                if c == "'":
                    k += 1; s = []
                    while True:
                        c = sql[k]
                        if c == '\\': s.append(sql[k + 1]); k += 2; continue
                        if c == "'":
                            if sql[k + 1] == "'": s.append("'"); k += 2; continue
                            k += 1; break
                        s.append(c); k += 1
                    vals.append(''.join(s))
                    continue
                if c == ',' or c == ')':
                    if cur:
                        t = ''.join(cur).strip(); cur = []
                        vals.append(None if t == 'NULL' else (float(t) if any(ch in t for ch in '.eE') else int(t)))
                    k += 1
                    if c == ')': break
                    continue
                cur.append(c); k += 1
            yield dict(zip(cols, vals))
            if sql[k] == ',': k += 1
        pos = k
