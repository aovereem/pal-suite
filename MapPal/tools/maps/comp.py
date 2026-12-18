import pickle, numpy as np, collections, sys
g=pickle.load(open(sys.argv[2],'rb')); G=g['G']; x0,y0,c=g['x0'],g['y0'],g['cell']
DZ=float(sys.argv[1])
by=collections.defaultdict(list)
for (i,j,l),z in G.items(): by[(i,j)].append((z,(i,j,l)))
par={}
def find(a):
    while par.get(a,a)!=a:
        par[a]=par.get(par[a],par[a]); a=par[a]
    return a
def uni(a,b):
    a,b=find(a),find(b)
    if a!=b: par[a]=b
for (i,j,l),z in G.items():
    for di in (-1,0,1):
        for dj in (-1,0,1):
            if di==0 and dj==0: continue
            for z2,k in by.get((i+di,j+dj),()):
                if abs(z2-z)<DZ: uni((i,j,l),k)
def node(x,y,z):
    i,j=round((x-x0)/c),round((y-y0)/c)
    best=min(by.get((i,j),[(1e9,None)]),key=lambda t:abs(t[0]-z)); return best[1]
lo=node(251.8,1.2,72.5); mid=node(255.5,3.4,84.8)
print('lower node',lo,'mid node',mid)
cl,cm=find(lo),find(mid)
print('same component:',cl==cm)
comp=collections.Counter(find(k) for k in G)
print('lower comp size',comp[cl],'mid comp size',comp[cm])
L=[(k,G[k]) for k in G if find(k)==cl]
zs=[z for k,z in L]; print('lower comp z %.1f-%.1f'%(min(zs),max(zs)))
xs=[x0+k[0]*c for k,z in L]; ys=[y0+k[1]*c for k,z in L]
print('lower comp x %.0f-%.0f y %.0f-%.0f'%(min(xs),max(xs),min(ys),max(ys)))
# nearest other-component nodes to lower comp boundary (3D)
others=[(k,z) for k,z in G.items() if find(k)!=cl and comp[find(k)]>500]
O=np.array([(x0+k[0]*c,y0+k[1]*c,z) for k,z in others]); Lp=np.array([(x0+k[0]*c,y0+k[1]*c,z) for k,z in L])
best=[]
for p in Lp[::2]:
    d=np.sqrt(((O-p)**2).sum(1)); m=d.argmin(); best.append((d[m],tuple(p),tuple(O[m]),comp[find(others[m][0])]))
best.sort()
seen=[]
for b in best:
    if any((b[1][0]-s[0])**2+(b[1][1]-s[1])**2<100 for s in seen): continue
    seen.append(b[1]); print('gap %.1f  lower (%.1f,%.1f,%.1f) -> (%.1f,%.1f,%.1f) comp %d'%(b[0],*b[1],*b[2],b[3]))
    if len(seen)>=8: break
print('--- near-misses: lower comp next to another comp, small height step')
near=collections.Counter(); ex={}
for k in L:
    (i,j,l)=k[0]; z=k[1]
    for di in range(-3,4):
        for dj in range(-3,4):
            for z2,k2 in by.get((i+di,j+dj),()):
                if find(k2)!=cl and comp[find(k2)]>300 and 1.0<=abs(z2-z)<6:
                    key=(round((x0+i*c)/5)*5,round((y0+j*c)/5)*5,find(k2))
                    near[key]+=1; ex[key]=(z,z2)
for key,n in near.most_common(25): print(key[:2],'comp size',comp[key[2]],'n',n,'z %.1f->%.1f'%ex[key])
