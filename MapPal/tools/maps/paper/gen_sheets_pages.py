import json, math, sys
sys.argv=['x']
D='/mnt/project-files/AddOns/MapPal/tools/maps/paper/'
A=json.load(open(D+'uimap_assign.json')); M=json.load(open(D+'masks.json')); SK=json.load(open(D+'skulls.json')); art=json.load(open(D+'art.json'))
P=json.load(open('/tmp/pp_pages.json'))
SP=json.load(open('/tmp/sheetpages.json'))
mid=int(sys.argv[1]) if len(sys.argv)>1 else 33
mid=33
sheets=[]
for u,v in sorted(A.items()):
    if u.startswith('_') or v[0]!=mid: continue
    r=[float(x) for x in v[1].split()]
    sc=SP[u][2]; mx=max(sc.values())
    pages=sorted(int(k) for k,s in sc.items() if s>=0.5*mx)
    sheets.append((u,r[4],r[5],r[7],r[8],pages))
def uv(s,x,y):
    u,mnx,mny,mxx,mxy,_=s; return (mxy-y)/(mxy-mny)*1002,(mxx-x)/(mxx-mnx)*668
def cell(u,U,V):
    i,j=int(U/1002*80),int(V/668*54); return 0<=i<80 and 0<=j<54 and M[u][j][i]=='1'
def ndist(u,U,V):
    i0,j0=U/1002*80,V/668*54
    return min(math.hypot(i+.5-i0,j+.5-j0) for j,row in enumerate(M[u]) for i,c in enumerate(row) if c=='1')
place={}; onsheet={s[0]:[] for s in sheets}
for pg in P[str(mid)]:
    for name,x,y,kind in pg['spots']:
        ins=[(s,)+uv(s,x,y) for s in sheets if pg['i'] in s[5]]
        ins=[c for c in ins if 0<=c[1]<=1002 and 0<=c[2]<=668]
        C=[c for c in ins if cell(c[0][0],c[1],c[2])]
        near=[c for c in C if any(math.hypot(p[0]-c[1],p[1]-c[2])<30 for p in SK.get(c[0][0],[]))]
        if kind=='boss' and near: C=near
        if not C and ins: C=[min(ins,key=lambda c:ndist(c[0][0],c[1],c[2]))]
        idx=sorted(sheets.index(c[0])+1 for c in C)
        place['%d,%d'%(math.floor(x+.5),math.floor(y+.5))]=idx
        for c in C: onsheet[c[0][0]].append(name)
        print(pg['i'],name,[c[0][0] for c in C])
for s in sheets: print(s[0],s[5],onsheet[s[0]])
json.dump({'sheets':sheets,'place':place},open('/tmp/p33.json','w'))
