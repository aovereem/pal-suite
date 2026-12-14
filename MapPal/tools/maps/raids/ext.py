import re, json
s=open('/tmp/cdb/full.sql',encoding='latin-1').read()
def rows(table):
    out=[]
    for m in re.finditer(r'INSERT INTO `%s` VALUES (.*?);\n'%table, s, re.S):
        body=m.group(1)
        for r in re.finditer(r"\((.*?)\)(?:,|$)", body):
            out.append(r.group(1))
    return out
def split(r):
    return [x for x in re.findall(r"'(?:[^'\\]|\\.)*'|[^,]+", r)]
# creature_template columns: find name + rank index
i=s.find('CREATE TABLE `creature_template`'); hdr=s[i:s.find(') ENGINE',i)]
cols=re.findall(r'^\s+`(\w+)`',hdr,re.M); ni=cols.index('Name'); ri=cols.index('Rank'); li=cols.index('MinLevel') if 'MinLevel' in cols else None
ct={}
for r in rows('creature_template'):
    f=split(r); ct[int(f[0])]=[f[ni].strip("'").replace("\\'","'"), int(f[ri]), int(f[li]) if li else 0]
sp={}
MAPS={409,249,469,309,509,531,533}
for r in rows('creature'):
    f=split(r)
    try: mp=int(f[2])
    except: continue
    if mp in MAPS: sp.setdefault(mp,[]).append([int(f[1]),float(f[4]),float(f[5]),float(f[6])])
go={}
i=s.find('CREATE TABLE `gameobject_template`'); 
gt={}
for r in rows('gameobject_template'):
    f=split(r); gt[int(f[0])]=[int(f[1]),f[3].strip("'").replace("\\'","'")]
for r in rows('gameobject'):
    f=split(r)
    try: mp=int(f[2])
    except: continue
    if mp in MAPS: go.setdefault(mp,[]).append([int(f[1]),float(f[3]) if False else float(f[4]),float(f[5]),float(f[6])])
json.dump({'ct':{k:v for k,v in ct.items()},'sp':sp,'go':go,'gt':gt},open('raw.json','w'))
for mp in sorted(sp):
    bs=sorted({ct[e][0] for e,*_ in sp[mp] if e in ct and ct[e][1]==3})
    print(mp,len(sp[mp]),len(go.get(mp,[])),bs)
