import sys, re, json
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import luaparse
from luaparse import parse_table_at, make_env, tokenize, P
R=sys.argv[1]; FACTION=sys.argv[2]; CLS=sys.argv[3]; OUT=sys.argv[4]
def rd(p): return open(R+'/'+p, encoding='utf-8').read()
def keys_of(src, name):
    m=re.search(r'QuestieDB\.%s\s*=\s*\{(.*?)\n\}'%name, src, re.S)
    return {k:int(v) for k,v in re.findall(r"\['(\w+)'\]\s*=\s*(\d+)", m.group(1))}
def load_raw(path, var):
    src=rd(path); keys=keys_of(src, var+'Keys')
    m=re.search(r'QuestieDB\.%sData\s*=\s*\[(=*)\['%var, src)
    eq=m.group(1); start=m.end(); end=src.index(']'+eq+']', start)
    inner=src[start:end]; i=inner.index('{')
    return keys, parse_table_at(inner, i, make_env(keys, CLS))
def fn_return(path, fname, keys):
    src=rd(path); m=re.search(r'function\s+\w+:%s\(\)'%fname, src)
    if not m: raise SystemExit('no fn %s in %s'%(fname,path))
    j=src.index('return {', m.end())
    return parse_table_at(src, j+len('return '), make_env(keys, CLS))
def faction_table(path, fname, keys, prefix='quest'):
    src=rd(path); m=re.search(r'function\s+\w+:%s\(\)'%fname, src)
    var=prefix+'Fixes'+FACTION
    j=src.index('local %s = {'%var, m.end())
    return parse_table_at(src, src.index('{', j), make_env(keys, CLS))
def apply(db, t, label, only=None):
    n=0
    for id_, f in t.items():
        if not isinstance(f, dict): continue
        e=db.setdefault(id_, {})
        for k,v in f.items():
            if isinstance(k,int):
                if only and k not in only: continue
                e[k]=v
            elif k=='breadcrumbs_add':
                cur=e.get(28) or {}; vals=list(cur.values())+list(v.values()); e[28]={i+1:x for i,x in enumerate(vals)}
        n+=1
    print('applied', label, n, file=sys.stderr)
C='src/corrections/Forever/'
luaparse.ZONES.update({k:int(v) for k,v in re.findall(r'^\s*([A-Z][A-Z0-9_]*)\s*=\s*(\d+)', rd('src/corrections/enum/zones.lua'), re.M)})
print('zone enum', len(luaparse.ZONES), file=sys.stderr)
qk, quests = load_raw('data/Forever/foreverQuestDB.lua', 'quest')
print('raw quests', len(quests), file=sys.stderr)
for path,fn in [('legacy/classicQuestFixes.lua','Load'),('generated/foreverBaseQuest.lua','Load'),('traces/foreverQuestTraces.lua','Load'),('traces/foreverQuestRelationTraces.lua','Load'),('foreverQuestFixes.lua','Load')]:
    apply(quests, fn_return(C+path, fn, qk), path)
apply(quests, faction_table(C+'legacy/classicQuestFixes.lua','LoadFactionFixes',qk), 'faction legacy')
apply(quests, faction_table(C+'foreverQuestFixes.lua','LoadDynamic',qk), 'faction forever')
ik, items = load_raw('data/Forever/foreverItemDB.lua', 'item')
print('raw items', len(items), file=sys.stderr)
for path in ['legacy/classicItemFixes.lua','generated/foreverBaseItem.lua','traces/foreverItemTraces.lua','foreverItemFixes.lua']:
    try: apply(items, fn_return(C+path,'Load',ik), path, only={1,2,3,6})
    except SystemExit as ex: print(ex, file=sys.stderr)
# XP
xp={}
for path in ['support/Forever/QuestXP/xpDB-classic.lua','support/Forever/QuestXP/xpDB-traces.lua']:
    for q,l,x in re.findall(r'\[(\d+)\]\s*=\s*\{\s*(\d+)\s*,\s*(\d+)\s*\}', rd(path)): xp[int(q)]=int(x)
rewards={}
for iid, it in items.items():
    for q in (it.get(6) or {}).values():
        if isinstance(q,int): rewards.setdefault(q,set()).add(iid)
def lst(v): return sorted(x for x in (v or {}).values() if isinstance(x,int)) if isinstance(v,dict) else []
def objectives(e):
    # what the quest sends you to: mobs to kill, objects to use, where items
    # drop (first 3 mobs/objects), and an area to explore
    o=e.get(10); mobs=[]; obs=[]; tr=None
    def add(l,x):
        if isinstance(x,int) and x not in l: l.append(x)
    if isinstance(o,dict):
        for v in (o.get(1) or {}).values():
            if isinstance(v,dict): add(mobs,v.get(1))
        for v in (o.get(5) or {}).values():
            if isinstance(v,dict): add(mobs,v.get(2))
        for v in (o.get(2) or {}).values():
            if isinstance(v,dict): add(obs,v.get(1))
        for v in (o.get(3) or {}).values():
            if not isinstance(v,dict): continue
            it=items.get(v.get(1))
            if not isinstance(it,dict): continue
            for x in lst(it.get(2))[:3]: add(mobs,x)
            for x in lst(it.get(3))[:3]: add(obs,x)
    t=e.get(9)
    if isinstance(t,dict) and isinstance(t.get(2),dict):
        for z,cs in t[2].items():
            if isinstance(z,int) and isinstance(cs,dict) and isinstance(cs.get(1),dict) and isinstance(cs[1].get(1),(int,float)):
                tr=[z, round(cs[1][1],1), round(cs[1][2],1), t.get(1) if isinstance(t.get(1),str) else '']; break
    return dict(m=mobs[:6], o=obs[:4], t=tr)
def mob_objectives(e):
    # every mob that counts for the quest: [npc, kind, itemID] with kind
    # k = kill it, c = kill credit, d = it drops an item the quest wants
    o=e.get(10); out=[]; seen=set()
    def add(n,k,i=0):
        if isinstance(n,int) and (n,i) not in seen: seen.add((n,i)); out.append([n,k,i])
    if isinstance(o,dict):
        for v in (o.get(1) or {}).values():
            if isinstance(v,dict): add(v.get(1),'k')
        for v in (o.get(5) or {}).values():
            if isinstance(v,dict):
                for x in lst(v.get(1)): add(x,'c')
                add(v.get(2),'c')
        for v in (o.get(3) or {}).values():
            if not isinstance(v,dict): continue
            iid=v.get(1); it=items.get(iid)
            if isinstance(it,dict):
                for x in lst(it.get(2)): add(x,'d',iid)
    return out
itemNames={iid:it.get(1) for iid,it in items.items() if isinstance(it,dict) and isinstance(it.get(1),str)}
res={}
for qid,e in quests.items():
    if not isinstance(qid,int) or not isinstance(e.get(1),str): continue
    res[qid]=dict(n=e[1], lv=e.get(5) if isinstance(e.get(5),int) else None, rl=e.get(4) if isinstance(e.get(4),int) else None,
      ra=e.get(6) or 0, cl=e.get(7) or 0, ps=lst(e.get(13)), pg=lst(e.get(12)), nx=e.get(22) if isinstance(e.get(22),int) else 0,
      bc=e.get(27) if isinstance(e.get(27),int) else 0, ex=lst(e.get(16)), rep=1 if (e.get(24) or 0)&1 else 0,
      par=e.get(25) if isinstance(e.get(25),int) else 0, xp=xp.get(qid,0), it=sorted(rewards.get(qid,[])),
      rr=[[r.get(1),r.get(2)] for r in (e.get(26) or {}).values() if isinstance(r,dict)],
      sb=[lst((e.get(2) or {}).get(k)) if isinstance(e.get(2),dict) else [] for k in (1,2,3)],
      z=e.get(17) if isinstance(e.get(17),int) else 0,
      sk=lst(e.get(18)) if isinstance(e.get(18),dict) else [],
      mr=lst(e.get(19)) if isinstance(e.get(19),dict) else [],
      ev=1 if (e.get(24) or 0)&2 else 0,
      fb=[lst((e.get(3) or {}).get(k)) if isinstance(e.get(3),dict) else [] for k in (1,2)],
      ob=objectives(e),
      mo=mob_objectives(e),
      io=sorted({v.get(1) for v in ((e.get(10) or {}).get(3) or {}).values() if isinstance(v,dict) and isinstance(v.get(1),int)}) if isinstance(e.get(10),dict) else [],
      ot=' '.join(x for x in (e.get(8) or {}).values() if isinstance(x,str)) if isinstance(e.get(8),dict) else '')
# NPCs and objects that start quests: name + where they stand
def cluster_of(sp, home):
    # where most of a mob's spawns are: the zone with most spawns (home first
    # on ties), then the densest spot in it: [zone, x, y, radius] in map %
    if not isinstance(sp, dict): return None
    best=None
    for z,cs in sp.items():
        if not isinstance(z,int) or not isinstance(cs,dict): continue
        pts=[(c[1],c[2]) for c in cs.values() if isinstance(c,dict) and isinstance(c.get(1),(int,float)) and c[1]>=0]
        if pts and (best is None or len(pts)>len(best[1]) or (len(pts)==len(best[1]) and z==home)): best=(z,pts)
    if not best:
        # instance spawns have no coordinates (-1, -1): keep the zone
        zs=[z for z in sp if isinstance(z,int) and isinstance(sp[z],dict) and sp[z]]
        return [home if home in zs else zs[0], None, None, None] if zs else None
    z,pts=best
    if len(pts)>400: pts=pts[::len(pts)//400+1]
    near=lambda p: [q for q in pts if (q[0]-p[0])**2+(q[1]-p[1])**2<=64]
    c=max(pts, key=lambda p: len(near(p)))
    g=near(c); x=sum(q[0] for q in g)/len(g); y=sum(q[1] for q in g)/len(g)
    d=sorted(((q[0]-x)**2+(q[1]-y)**2)**0.5 for q in g)
    rad=max(2.0, d[int(len(d)*0.85)] if len(d)>1 else 2.0)
    return [z, round(x,1), round(y,1), round(rad,1)]
def spawn_of(sp, home):
    if not isinstance(sp, dict): return None
    zs=[z for z in sp if isinstance(z,int) and isinstance(sp[z],dict) and sp[z]]
    if not zs: return None
    z=home if home in zs else zs[0]
    c=sp[z].get(1)
    if isinstance(c,dict) and isinstance(c.get(1),(int,float)): return [z, round(c[1],1), round(c[2],1)]
    return [z, None, None]
nk, npcs = load_raw('data/Forever/foreverNpcDB.lua', 'npc')
for path in ['legacy/classicNPCFixes.lua','generated/foreverBaseNpc.lua','traces/foreverNpcTraces.lua','foreverNPCFixes.lua']:
    apply(npcs, fn_return(C+path,'Load',nk), path, only={1,4,5,7,9,13,14,15})
apply(npcs, faction_table(C+'legacy/classicNPCFixes.lua','LoadFactionFixes',nk,'npc'), 'npc faction legacy', only={7,9})
ok_, objs = load_raw('data/Forever/foreverObjectDB.lua', 'object')
for path in ['legacy/classicObjectFixes.lua','generated/foreverBaseObject.lua','traces/foreverObjectTraces.lua','foreverObjectFixes.lua']:
    try: apply(objs, fn_return(C+path,'Load',ok_), path, only={1,4,5})
    except SystemExit as ex: print(ex, file=sys.stderr)
need_n=set(); need_o=set(); mob_n=set(); mob_o=set()
for q in res.values():
    need_n.update(q['sb'][0]); need_o.update(q['sb'][1]); need_n.update(q['fb'][0]); need_o.update(q['fb'][1])
    mob_n.update(q['ob']['m']); mob_o.update(q['ob']['o'])
# flight masters (npcFlags 8) and innkeepers (128) friendly to us, for the turn-in route
TRAVEL={}
for i,e in npcs.items():
    if isinstance(e,dict) and isinstance(e.get(15),int) and e[15] & (8|128) and 'H' in (e.get(13) or '') and isinstance(e.get(1),str):
        at=spawn_of(e.get(7), e.get(9))
        if at and at[1] is not None: TRAVEL[i]=dict(n=e[1], k=('f' if e[15]&8 else 'i'), at=at)
NP={}
for i in need_n:
    e=npcs.get(i)
    if not isinstance(e,dict) or not isinstance(e.get(1),str): continue
    NP[i]=dict(n=e[1], f=e.get(13) if isinstance(e.get(13),str) else '', sub=e.get(14) if isinstance(e.get(14),str) else '', at=spawn_of(e.get(7), e.get(9)))
for i in mob_n:
    e=npcs.get(i)
    if not isinstance(e,dict) or not isinstance(e.get(1),str): continue
    lv=[e.get(4), e.get(5)] if isinstance(e.get(4),int) else None
    if i in NP: NP[i]['lv']=lv; continue
    NP[i]=dict(n=e[1], f=e.get(13) if isinstance(e.get(13),str) else '', sub=e.get(14) if isinstance(e.get(14),str) else '', at=cluster_of(e.get(7), e.get(9)), lv=lv)
OB={}
for i in need_o | mob_o:
    e=objs.get(i)
    if not isinstance(e,dict) or not isinstance(e.get(1),str): continue
    OB[i]=dict(n=e[1], at=spawn_of(e.get(4), e.get(5)) if i in need_o else cluster_of(e.get(4), e.get(5)))
# zones: areaID -> [uiMapID, display name]
ZN={}
zsrc=rd('support/Forever/Zones/areaIdToUiMapId.lua')
for a,m,c in re.findall(r'\[(\d+)\]\s*=\s*(\d+),\s*--\s*([^\n]+)', zsrc):
    name=c.split('->')[-1].strip() if '->' in c else c.strip()
    if a not in ZN or ZN[a][0]==0: ZN[int(a)]=[int(m), name]
for a,nm in re.findall(r'^\s*\[(\d+)\]\s*=\s*\{\s*"([^"]+)"', rd('support/Forever/Zones/dungeons.lua'), re.M):
    a=int(a)
    if a in ZN: ZN[a][1]=nm
    else: ZN[a]=[0,nm]
print('npcs', len(NP), 'objects', len(OB), 'zones', len(ZN), file=sys.stderr)
# dungeons and raids (quests whose zone is one of these get a dungeon/raid mark)
NOT_INSTANCE={'Deeprun Tram','Hall of Legends',"Champions' Hall",'Alterac Valley','Warsong Gulch','Arathi Basin'}
RAIDS={"Onyxia's Lair","Zul'Gurub",'Molten Core','Blackwing Lair',"Temple of Ahn'Qiraj","Ruins of Ahn'Qiraj",'Naxxramas'}
DG={}
for a,nm,alts in re.findall(r'^\s*\[(\d+)\]\s*=\s*\{\s*"([^"]+)"\s*,\s*(nil|\{[^}]*\})', rd('support/Forever/Zones/dungeons.lua'), re.M):
    if nm in NOT_INSTANCE: continue
    ids=[int(a)]+[int(x) for x in re.findall(r'\d+', alts)] if alts!='nil' else [int(a)]
    for i in ids: DG[i]=[nm, 1 if nm in RAIDS else 0]
print('instances', len(DG), file=sys.stderr)
# instance area IDs (main + alternates) are named after the instance;
# leftover placeholder names are dropped (the game names them at runtime)
for i,(nm,_) in DG.items():
    if i in ZN: ZN[i][1]=nm
    else: ZN[i]=[0,nm]
for a in ZN:
    if ZN[a][1]=='Referenced dungeon area': ZN[a][1]=''
res={'itemNames':{i:itemNames[i] for i in {m[2] for q in res.values() for m in q['mo'] if m[2]} | {x for q in res.values() for x in q['io']} if i in itemNames},'quests':res,'npcs':NP,'objects':OB,'zones':ZN,'travel':TRAVEL,'dungeons':DG}
json.dump(res, open(OUT,'w'))
print('quests out', len(res['quests']), file=sys.stderr)
