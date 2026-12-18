# MapPal Floors view: pre-render each floor of a dungeon at 4 view angles (1024x1024 RGBA TGA, transparent)
# usage: python3 floors3d.py <Zdir> <name e.g. Scholo> <floors: Z-file index list top..bottom order low->high> <tex TGAs low->high> <outdir> <luaout> <instanceID>
import math, sys, json, numpy as np
from PIL import Image, ImageDraw
Zdir, NAME, outdir, luaout, IID = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5])
cfg=json.loads(sys.argv[6])  # {"z":["R_Scholo0_Z.npz",...] low->high, "tex":[tga paths] low->high, "frame":[top,left,ypp], "pages":[page index per floor low->high]}
# 'frames': one [top,left,ypp] per floor (low->high) when the floors' map pictures differ (Dire Maul's wings)
FRAMES=cfg.get('frames') or [cfg['frame']]*len(cfg['z'])
STEP=int(cfg.get('step',2)); WALL=3.5; SQ=0.55; ZX=float(cfg.get('zx',1.4)); SIZE=1024; ANGLES=cfg.get('angles',[35,80,125,170,215,260,305,350]); LIFTMAX=80; PEEL=420
grids=[]
for zf in cfg['z']:
    z=np.load(Zdir+'/'+zf)
    grids.append((z['Z'][::STEP,::STEP],float(z['x0']),float(z['y0']),float(z['cell'])*STEP))
texs=[Image.open(t).convert('RGB') for t in cfg['tex']]
xs=[];ys=[];zs=[]
for Z,x0,y0,c in grids:
    ii,jj=np.where(~np.isnan(Z)); xs+=list(x0+ii*c); ys+=list(y0+jj*c); zs+=list(Z[ii,jj])
CX,CY=(min(xs)+max(xs))/2,(min(ys)+max(ys))/2
zlo,zhi=min(zs),max(zs)+WALL
# one scale for every angle: the widest view fits
def raw(x,y,z,ang,S):
    ca,sa=math.cos(ang),math.sin(ang)
    e,s_=-(y-CY),-(x-CX)
    rx=e*ca-s_*sa; ry=e*sa+s_*ca
    return rx*S, ry*S*SQ - z*S*ZX, ry
corn=[(x,y) for x in (min(xs),max(xs)) for y in (min(ys),max(ys))]
best=None
for a in ANGLES:
    ang=math.radians(a)
    p=[raw(x,y,z,ang,1) for x,y in corn for z in (zlo,zhi)]
    w=max(q[0] for q in p)-min(q[0] for q in p); h=max(q[1] for q in p)-min(q[1] for q in p)
    s=min((SIZE-40)/w,(SIZE-40-LIFTMAX)/h)
    best=s if best is None else min(best,s)
S=best
params=[]
def tex(i,x,y):
    top,left,ypp=FRAMES[i]
    u=min(1023,max(0,int((left-y)/ypp))); v=min(1023,max(0,int((top-x)/ypp)))
    return texs[i].getpixel((u,v))
def shade(c,f): return tuple(max(0,min(255,int(k*f))) for k in c)+(255,)
def save_tga(img,path):
    w,h=img.size
    a=np.asarray(img.convert('RGBA'))[::-1,:,[2,1,0,3]]
    with open(path,'wb') as f:
        f.write(bytes([0,0,2,0,0,0,0,0,0,0,0,0,w&255,w>>8,h&255,h>>8,32,8])); f.write(a.tobytes())
for ai,a in enumerate(ANGLES):
    ang=math.radians(a)
    p=[raw(x,y,z,ang,S) for x,y in corn for z in (zlo,zhi)]
    minx=min(q[0] for q in p); maxx=max(q[0] for q in p); miny=min(q[1] for q in p); maxy=max(q[1] for q in p)
    ox=minx-(SIZE-(maxx-minx))/2; oy=miny-(SIZE-LIFTMAX-(maxy-miny))/2-LIFTMAX  # room above for the lift
    params.append(dict(ang=a,ox=ox,oy=oy))
    def P(x,y,z):
        q=raw(x,y,z,ang,S); return (q[0]-ox,q[1]-oy)
    for fi,(Z,x0,y0,c) in enumerate(grids):
        img=Image.new('RGBA',(SIZE,SIZE),(0,0,0,0)); d=ImageDraw.Draw(img)
        n,m=Z.shape; filled=~np.isnan(Z)
        pad=np.pad(filled,1); near=np.zeros_like(filled)
        for di in (-1,0,1):
            for dj in (-1,0,1): near|=pad[1+di:1+di+n,1+dj:1+dj+m]
        wall=near&~filled
        Zp=np.pad(Z,1,constant_values=np.nan)
        items=[(i,j,'f') for i,j in zip(*np.where(filled))]+[(i,j,'w') for i,j in zip(*np.where(wall))]
        items.sort(key=lambda it: raw(x0+it[0]*c,y0+it[1]*c,0,ang,1)[2])
        for i,j,k in items:
            x=x0+i*c; y=y0+j*c; h=c/2
            if k=='f':
                z=Z[i,j]; col=tex(fi,x,y)
                zx=(Zp[i+2,j+1]-Zp[i,j+1]) if not (np.isnan(Zp[i+2,j+1]) or np.isnan(Zp[i,j+1])) else 0
                zy=(Zp[i+1,j+2]-Zp[i+1,j]) if not (np.isnan(Zp[i+1,j+2]) or np.isnan(Zp[i+1,j])) else 0
                f=1.0+0.25*float(np.clip((zx+zy)/c,-2,2))
                topc=shade(col,f); topz=z; sidec=shade(col,0.45); bot=z-1.0
            else:
                nb=Zp[i:i+3,j:j+3]; nb=nb[~np.isnan(nb)]
                topz=nb.max()+WALL; bot=max(nb.min()-0.5,nb.max()-1.2)  # cap: a wall between a ledge and a far lower floor is a slab, not a column
                topc=(150,132,112,255); sidec=(62,52,44,255)
            corners=[(x-h,y-h),(x+h,y-h),(x+h,y+h),(x-h,y+h)]
            cdep=raw(x,y,0,ang,1)[2]
            for p1,p2 in zip(corners,corners[1:]+corners[:1]):
                mx,my=(p1[0]+p2[0])/2,(p1[1]+p2[1])/2
                if raw(mx,my,0,ang,1)[2]<=cdep+1e-6: continue
                if k=='f':
                    di=int(round((mx-x)/h)); dj=int(round((my-y)/h))
                    nz=Zp[i+1+di,j+1+dj]
                    if not np.isnan(nz) and nz>=topz-0.05: continue
                    b2=bot if np.isnan(nz) else max(nz,topz-1.2)
                else: b2=bot
                d.polygon([P(p1[0],p1[1],topz),P(p2[0],p2[1],topz),P(p2[0],p2[1],b2),P(p1[0],p1[1],b2)],fill=sidec)
            d.polygon([P(a_,b_,topz) for a_,b_ in corners],fill=topc)
        img.save(outdir+'/%s_F%d_A%d.png'%(NAME,fi,ai))
        save_tga(img,outdir+'/%s_F%d_A%d.tga'%(NAME,fi,ai))
        print('done',fi,ai,flush=True)
# Lua: projection per angle (1024 canvas units), floors low->high with their page index
L=['-- MapPal Floors view data (generated by tools/maps/iso/floors3d.py): pre-rendered floors at 4 angles',
   'local _, ns = ...','local DM = ns.DungeonMap','DM.FLOORS3D = DM.FLOORS3D or {}',
   'DM.FLOORS3D[%d] = {'%IID,
   '\tname = "%s", size = %d, S = %.6f, SQ = %.3f, ZX = %.3f, cx = %.3f, cy = %.3f, lift = %d, peel = %d,'%(NAME,SIZE,S,SQ,ZX,CX,CY,LIFTMAX//2,PEEL),
   '\tpages = { %s }, -- dungeon map page of each floor, lowest first'%', '.join(str(p) for p in cfg['pages']),
   '\tzmid = { %s }, -- typical floor height, for spots without one'%', '.join('%.1f'%float(np.nanmedian(g[0])) for g in grids),
   ]
L.append("\tbbox = { -- each floor's drawn part per angle (picture px x0, y0, x1, y1, before lift), lowest floor first")
for ai in range(len(ANGLES)):
    L.append('\t\t{ '+', '.join('{ %d, %d, %d, %d }'%Image.open(outdir+'/%s_F%d_A%d.png'%(NAME,f,ai)).getchannel('A').getbbox() for f in range(len(grids)))+' },')
L.append('\t},')
L.append('\tangles = {')
for p in params: L.append('\t\t{ ang = %d, ox = %.3f, oy = %.3f },'%(p['ang'],p['ox'],p['oy']))
L+=['\t},','}']
open(luaout,'w').write('\n'.join(L)+'\n')
print('S',S)
