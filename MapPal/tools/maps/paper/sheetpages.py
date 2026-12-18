import json, os
from PIL import Image
A=json.load(open('/mnt/project-files/AddOns/MapPal/tools/maps/paper/uimap_assign.json'))
M=json.load(open('/mnt/project-files/AddOns/MapPal/tools/maps/paper/masks.json'))
P=json.load(open('/tmp/pp_pages.json'))
imgs={}
def img(tex):
    if tex not in imgs:
        f='/mnt/project-files/AddOns/MapPal/Maps/'+os.path.basename(tex)+'.tga'
        if not os.path.exists(f): f='/mnt/user-data/uploads/AddOns/MapPal/Maps/'+os.path.basename(tex)+'.tga'
        imgs[tex]=Image.open(f).convert('RGBA')
    return imgs[tex]
def drawn(p,x,y):
    u=(p['left']-y)/p['ypp']/1024; v=(p['top']-x)/p['ypp']/1024
    if not(0<=u<1 and 0<=v<1): return False
    im=img(p['tex']); W,H=im.size; px=im.getpixel((int(u*W),int(v*H)))
    return px[3]>0 and sum(px[:3])>110
out={}
for u,(mid,r) in A.items() if False else []: pass
for u,v in A.items():
    if u.startswith('_'): continue
    mid,r=v
    if str(mid) not in P: continue
    r=[float(x) for x in r.split()]; mnx,mny,mxx,mxy=r[4],r[5],r[7],r[8]
    cells=[(i,j) for j,row in enumerate(M[u]) for i,c in enumerate(row) if c=='1']
    sc={}
    for p in P[str(mid)]:
        n=0
        for i,j in cells:
            U=(i+.5)/80*1002; V=(j+.5)/54*668
            y=mxy-U/1002*(mxy-mny); x=mxx-V/668*(mxx-mnx)
            if drawn(p,x,y): n+=1
        sc[p['i']]=round(n/max(1,len(cells)),2)
    out[u]=(mid,len(cells),sc)
    print(mid,u,len(cells),sc)
json.dump(out,open('/tmp/sheetpages.json','w'))
