import json,sys
D=json.load(open(sys.argv[1]))
d={int(k):v for k,v in D['quests'].items()}
NP={int(k):v for k,v in D['npcs'].items()}; TR={int(k):v for k,v in D.get('travel',{}).items()}; OB={int(k):v for k,v in D['objects'].items()}
ZN={int(k):v for k,v in D['zones'].items()}
H=2+16+32+128+8589934592
ok=lambda q: q['ra']==0 or (q['ra'] & H)
EVENT_SORTS={-404,-402,-378,-376,-375,-374,-370,-369,-366,-364,-41,-22,-21,-368,-365,-25}
PROF_SORTS={-24,-101,-121,-181,-182,-201,-264,-304,-324,-371,-373,-377,-398}
def other_faction(q):
    # started only by NPCs that won't talk to the Horde
    n,o,it=q['sb']
    if o or it or not n: return False
    fs=[NP[x].get('f') or '' for x in n if x in NP]
    return bool(fs) and all(f and 'H' not in f for f in fs)
keep={i for i,q in d.items() if ok(q) and not other_faction(q)}
nxt={}
def add(a,b):
    if a in keep and b in keep and a!=b: nxt.setdefault(a,set()).add(b)
for i,q in d.items():
    for p in q['ps']+q['pg']: add(p,i)
    if q['bc']: add(i,q['bc'])
    if q['nx']: add(i,q['nx'])
def s(x): return '"'+x.replace('\\','\\\\').replace('"','\\"')+'"'
def L_(v): return '{'+','.join(str(x) for x in v if x in keep)+'}'
def pick(ids, tab, horde=False):
    best=None
    for i in ids:
        e=tab.get(i)
        if not e: continue
        score=(1 if e.get('at') and e['at'][1] is not None else 0)*2+(1 if (not horde or 'H' in (e.get('f') or '')) else 0)
        if best is None or score>best[0]: best=(score,i)
    return best[1] if best else 0
usedN=set(); usedO=set(); usedZ=set()
L=['-- Generated from QuestieDB (Forever, %s). Do not edit; rebuild with tools/build.py + tools/gen.py.' % sys.argv[3],
   '-- quests: { name, questLevel, requiredLevel, raceMask, classMask, {next quest IDs}, xp, {reward item IDs}, {factionID, rep, ...},',
   '--   flags(1=repeatable 2=breadcrumb 4=needs event 8=needs profession skill), {preQuestGroup: all needed}, {preQuestSingle: one needed},',
   '--   {exclusiveTo}, nextQuestInChain, breadcrumbFor, parentQuest, starterNPC, starterObject, starterItem, zoneOrSort, {minRep faction, value},',
   '--   finisherNPC, finisherObject }',
   'local _, ns = ...','ns.data = {']
for i in sorted(keep):
    q=d[i]
    rr=[]; [rr.extend([f,v]) for f,v in q['rr'] if isinstance(f,int) and isinstance(v,(int,float))]
    fl=(1 if q['rep'] else 0)|(2 if q['bc'] else 0)|(4 if (q.get('ev') or q['z'] in EVENT_SORTS) else 0)|(8 if (q.get('sk') or q['z'] in PROF_SORTS) else 0)
    n=pick(q['sb'][0],NP,True); o=pick(q['sb'][1],OB); it=q['sb'][2][0] if q['sb'][2] else 0
    if n: usedN.add(n)
    if o: usedO.add(o)
    if q['z']>0: usedZ.add(q['z'])
    mr=q.get('mr') or []
    fn=pick(q.get('fb',[[],[]])[0],NP,True); fo=pick(q.get('fb',[[],[]])[1],OB)
    if fn: usedN.add(fn)
    if fo: usedO.add(fo)
    L.append('[%d]={%s,%s,%s,%d,%d,{%s},%d,{%s},{%s},%d,%s,%s,%s,%d,%d,%d,%d,%d,%d,%d,{%s},%d,%d},'%(i,s(q['n']),q['lv'] if q['lv'] is not None else 'nil',q['rl'] if q['rl'] is not None else 'nil',q['ra'],q['cl'],
      ','.join(map(str,sorted(nxt.get(i,())))),q['xp'],','.join(map(str,q['it'])),','.join(str(int(x)) for x in rr),fl,
      L_(q['pg']),L_(q['ps']),L_(q['ex']),q['nx'] if q['nx'] in keep else 0,q['bc'] if q['bc'] in keep else 0,q['par'] if q['par'] in keep else 0,
      n,o,it,q['z'],','.join(str(int(x)) for x in mr[:2]),fn,fo))
L.append('}')
def at(e):
    a=e.get('at')
    if not a: return '0,nil,nil'
    usedZ.add(a[0])
    return '%d,%s,%s'%(a[0], 'nil' if a[1] is None else a[1], 'nil' if a[2] is None else a[2])
L.append('-- npcs/objects that start quests: { name, zone(areaID), x, y, title }')
L.append('ns.npcs = {')
for i in sorted(usedN): e=NP[i]; L.append('[%d]={%s,%s,%s},'%(i,s(e['n']),at(e),s(e.get('sub') or '')))
L.append('}'); L.append('ns.objects = {')
for i in sorted(usedO): e=OB[i]; L.append('[%d]={%s,%s},'%(i,s(e['n']),at(e)))
L.append('}'); L.append('-- flight masters ("f") and innkeepers ("i") who serve the Horde: { kind, name, zone(areaID), x, y }')
L.append('ns.travel = {')
for i in sorted(TR):
    e=TR[i]; a=e['at']; usedZ.add(a[0]); L.append('{"%s",%s,%d,%s,%s},'%(e['k'],s(e['n']),a[0],a[1],a[2]))
L.append('}'); L.append('-- zones: areaID -> { uiMapID, zone name }'); L.append('ns.zones = {')
for z in sorted(usedZ):
    if z in ZN: L.append('[%d]={%d,%s},'%(z,ZN[z][0],s(ZN[z][1])))
L.append('}')
open(sys.argv[2],'w',encoding='utf-8').write('\n'.join(L)+'\n')
print(len(keep), sum(1 for i in keep if i in nxt), len(usedN), len(usedO), len(usedZ))
