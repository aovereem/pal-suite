import json, math
A=json.load(open('/mnt/project-files/AddOns/MapPal/tools/maps/paper/uimap_assign.json'))
M=json.load(open('masks.json')); SK=json.load(open('skulls.json')); spots=json.load(open('spots.json'))
art=json.load(open('art.json'))
SKIP={229,289,33,469,230}
NAMES={'162':"Construct Quarter",'163':"Arachnid Quarter",'164':"Military Quarter",'165':"Plague Quarter",'166':"All quarters",'167':"Frostwyrm Lair",
'221':"Upper caves",'222':"Moonshrine and Aku'mai",'223':"The Forgotten Pool",'226':"The Hall of Gears",'227':"Launch Bay",'228':"Engineering Labs",'229':"Tinkers' Court",
'230':"Uldaman",'231':"Khaz'goroth's Seat",'235':"Gordok Commons",'236':"Capital Gardens",'237':"Court of the Highborne",'238':"Prison of Immol'thar",'239':"Warpwood Quarter",'240':"Shrine of Eldretharr",
'280':"Outer caves",'281':"Earth Song Falls",'291':"The mine",'292':"Ironclad Cove",'302':"Graveyard",'303':"Library",'304':"Armory",'305':"Cathedral",
'317':"Live side",'318':"Dead side",'319':"The Hive",'320':"Temple entrance",'321':"C'Thun's chamber"}
bymap={}
for u,v in A.items():
    if u.startswith('_') or u in ('242','243'): continue
    mid,r=v; r=[float(x) for x in r.split()]
    if mid in SKIP: continue
    bymap.setdefault(mid,[]).append((u,r[4],r[5],r[7],r[8]))
def uv(s,x,y):
    u,mnx,mny,mxx,mxy=s
    return (mxy-y)/(mxy-mny)*1002,(mxx-x)/(mxx-mnx)*668
def cell(u,U,V):
    i,j=int(U/1002*80),int(V/668*54)
    return 0<=i<80 and 0<=j<54 and M[u][j][i]=='1'
def ndist(u,U,V):
    i0,j0=U/1002*80,V/668*54; best=1e9
    for j,row in enumerate(M[u]):
        for i,c in enumerate(row):
            if c=='1': best=min(best,math.hypot(i+.5-i0,j+.5-j0))
    return best
def rle(rows):
    out=[]
    for row in rows:
        runs=[];cur='0';n=0
        for c in row:
            if c==cur: n+=1
            else: runs.append(n); cur=c; n=1
        runs.append(n)
        AL='0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'
        enc=[]
        for k in runs:
            while k>61: enc+=[AL[61],AL[0]]; k-=61
            enc.append(AL[k])
        out.append(''.join(enc))
    return '/'.join(out)
lua={}
for mid,sheets in sorted(bymap.items()):
    order=[s[0] for s in sheets]
    place={}
    for name,x,y in spots.get(str(mid),[]):
        C=[]; inside=[]
        for s in sheets:
            U,V=uv(s,x,y)
            if 0<=U<=1002 and 0<=V<=668:
                inside.append((s,U,V))
                if cell(s[0],U,V): C.append((s,U,V))
        if not inside: continue
        if len(C)>1:
            near=[c for c in C if any(math.hypot(p[0]-c[1],p[1]-c[2])<30 for p in SK[c[0][0]])]
            if near:
                areas={c[0][0]:(c[0][3]-c[0][1])*(c[0][4]-c[0][2]) for c in C}
                mn=min(areas[c[0][0]] for c in near)
                C=near+[c for c in C if c not in near and areas[c[0][0]]>1.8*mn]
        if not C:
            C=[min(inside,key=lambda c:ndist(c[0][0],c[1],c[2]))]
        idx=sorted(order.index(c[0][0])+1 for c in C)
        place['%d,%d'%(math.floor(x+0.5),math.floor(y+0.5))]=idx
    sh=[]
    for s in sheets:
        u,mnx,mny,mxx,mxy=s
        w=mxy-mny; h=mxx-mnx
        if abs(h/w-668/1002)>0.02: print('ratio',mid,u,h/w)
        pre=art[u]['prefix'] if u not in ('306','307','308','309') else None
        path='Interface\\\\WorldMap\\\\'+'\\\\'.join(pre.split('/')[2:])
        nm=NAMES.get(u, '')
        sh.append('\t\t\t\t{ name = "%s", ui = %s, art = "%s", top = %.2f, left = %.2f, w = %.2f,\n\t\t\t\t\tmask = "%s" },'%(nm.replace('"','\\"'),u,path,mxx,mxy,w,rle(M[u])))
    pl=', '.join('["%s"] = { %s }'%(k,', '.join(map(str,v))) for k,v in place.items() if len(sheets)>1)
    lua[mid]='\t\tpaper = {\n\t\t\tsheets = {\n'+'\n'.join(sh)+'\n\t\t\t},\n'+('\t\t\tplace = { %s },\n'%pl if pl else '')+'\t\t},\n'
json.dump({str(k):v for k,v in lua.items()},open('paper_lua.json','w'))
print(sorted(lua), sum(len(v) for v in lua.values()))
print(lua[48][:600])
