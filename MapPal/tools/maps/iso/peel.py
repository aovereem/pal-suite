import math, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
U='/mnt/user-data/uploads/AddOns/MapPal/Maps/'
MW='/mnt/user-data/uploads/AddOns/_retired/mapwork/'
FLOORS=[('Lower',0),('Middle',1),('Upper',2)]
rows=[l.rstrip('\n').split('\t') for l in open('/tmp/scholo.tsv')]
pg=[r for r in rows if r[0]=='PAGE'][0]; top,left,ypp=float(pg[3]),float(pg[4]),float(pg[5])
stops=[(int(r[1]),r[2],float(r[3]),float(r[4]),int(r[5])) for r in rows if r[0]=='STOP']
legs=[[tuple(map(float,p.split(','))) for p in r[2].split(';')] for r in rows if r[0]=='LEG']
S=2.6; ZS=S*1.4; FG=0
import sys
FOCUS=int(sys.argv[1]); LIFT={0:0,1:40,2:80}; PEEL=520
OFF={fi:(LIFT[fi] + (PEEL if fi>FOCUS else 0)) for fi in (0,1,2)}; ANG=math.radians(35); SQ=0.55; STEP=2; WALL=3.5
ca,sa=math.cos(ANG),math.sin(ANG)
grids={}
for name,fi in FLOORS:
    z=np.load(MW+'R_Scholo%d_Z.npz'%fi)
    grids[fi]=(z['Z'][::STEP,::STEP],float(z['x0']),float(z['y0']),float(z['cell'])*STEP)
def floor_of(z): return 2 if z>=108.2 else (1 if z>=77.2 else 0)
CX,CY=None,None
def plane(x,y): return (-y, -x)
xs=[];ys=[]
for fi,(Z,x0,y0,c) in grids.items():
    ii,jj=np.where(~np.isnan(Z)); xs+= list(x0+ii*c); ys+=list(y0+jj*c)
CX,CY=(min(xs)+max(xs))/2,(min(ys)+max(ys))/2
def proj(x,y,z,fi):
    e,s_=-(y-CY),-(x-CX)
    rx=e*ca-s_*sa; ry=e*sa+s_*ca
    return rx*S, ry*S*SQ - z*ZS - OFF.get(fi,0), ry
# bounds
OFF0=dict(OFF); OFF.update({0:0,1:40,2:80+PEEL})
pts=[proj(x,y,z,fi) for fi in grids for x in (min(xs),max(xs)) for y in (min(ys),max(ys)) for z in (70,145)]
OFF.clear(); OFF.update(OFF0)
minx=min(p[0] for p in pts)-200; maxx=max(p[0] for p in pts)+300
miny=min(p[1] for p in pts)-60; maxy=max(p[1] for p in pts)+40
W,H=int(maxx-minx),int(maxy-miny)
img=Image.new('RGBA',(W,H),(14,12,10,255))
def P(x,y,z,fi):
    a,b,_=proj(x,y,z,fi); return (a-minx,b-miny)
texs={0:Image.open(U+'Scholomance_Lower.tga').convert('RGB'),1:Image.open(U+'Scholomance_Middle.tga').convert('RGB'),2:Image.open(U+'Scholomance_Upper.tga').convert('RGB')}
def tex(fi,x,y):
    u=(left-y)/ypp; v=(top-x)/ypp
    u=min(1023,max(0,int(u))); v=min(1023,max(0,int(v)))
    return texs[fi].getpixel((u,v))
def shade(c,f): return tuple(max(0,min(255,int(k*f))) for k in c)
# light from upper-left
for name,fi in FLOORS:
    layer=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(layer)
    Z,x0,y0,c=grids[fi]
    n,m=Z.shape
    items=[]
    filled=~np.isnan(Z)
    # wall cells: empty cells touching floor
    pad=np.pad(filled,1)
    near=np.zeros_like(filled)
    for di in (-1,0,1):
        for dj in (-1,0,1):
            near|=pad[1+di:1+di+n,1+dj:1+dj+m]
    wall=near&~filled
    Zp=np.pad(Z,1,constant_values=np.nan)
    for i in range(n):
        for j in range(m):
            if filled[i,j]:
                items.append((i,j,'f'))
            elif wall[i,j]:
                items.append((i,j,'w'))
    def depth(it):
        i,j,_=it; x=x0+i*c; y=y0+j*c
        return proj(x,y,0,0)[2]
    items.sort(key=depth)
    for i,j,k in items:
        x=x0+i*c; y=y0+j*c; h=c/2
        if k=='f':
            z=Z[i,j]; base=z
            col=tex(fi,x,y)
            # slope shading from neighbours
            zx=(Zp[i+2,j+1]-Zp[i,j+1]) if not np.isnan(Zp[i+2,j+1]) and not np.isnan(Zp[i,j+1]) else 0
            zy=(Zp[i+1,j+2]-Zp[i+1,j]) if not np.isnan(Zp[i+1,j+2]) and not np.isnan(Zp[i+1,j]) else 0
            f=1.0+0.25*np.clip((zx+zy)/c,-2,2)
            topc=shade(col,f); topz=z
            sidec=shade(col,0.45)
        else:
            nb=Zp[i:i+3,j:j+3]; nb=nb[~np.isnan(nb)]
            base=nb.min()-0.5; topz=nb.max()+WALL
            topc=(150,132,112); sidec=(62,52,44)
        corners=[(x-h,y-h),(x+h,y-h),(x+h,y+h),(x-h,y+h)]
        # sides facing the viewer: draw from base-down (floors: a slab 1 yd) to top
        bot = (base-1.0) if k=='f' else base
        for a,b in zip(corners,corners[1:]+corners[:1]):
            pa,pb=proj(a[0],a[1],0,0),proj(b[0],b[1],0,0)
            # outward normal check: midpoint farther from centre in ry -> faces viewer
            mx,my=(a[0]+b[0])/2,(a[1]+b[1])/2
            if proj(mx,my,0,0)[2] <= proj(x,y,0,0)[2]+1e-6: continue
            if k=='f':
                # neighbour across this edge
                di=int(round((mx-x)/h)); dj=int(round((my-y)/h))
                nz=Zp[i+1+di,j+1+dj]
                if not np.isnan(nz) and nz>=topz-0.05: continue
                b2=bot if np.isnan(nz) else max(nz, topz-1.2)  # a step or a thin slab, never a solid pillar
            else: b2=bot
            poly=[P(a[0],a[1],topz,fi),P(b[0],b[1],topz,fi),P(b[0],b[1],b2,fi),P(a[0],a[1],b2,fi)]
            d.polygon(poly,fill=sidec)
        d.polygon([P(a,b,topz,fi) for a,b in corners],fill=topc)
    if fi<FOCUS:
        arr=np.asarray(layer).astype(np.float32); arr[...,:3]*=0.45; layer=Image.fromarray(arr.astype(np.uint8),'RGBA')
    if fi>FOCUS:
        a_=layer.split()[3].point(lambda v:int(v*0.22)); layer.putalpha(a_)
    img.alpha_composite(layer)
    # route on this floor, drawn with it so higher floors cover it
    d2=ImageDraw.Draw(img)
    for L in legs:
        runs=[];cur=[]
        for p in L:
            if floor_of(p[2])==fi: cur.append(P(p[0],p[1],p[2]+0.6,fi))
            elif cur: runs.append(cur);cur=[]
        if cur: runs.append(cur)
        for r in runs:
            if len(r)<2: continue
            if fi==FOCUS:
                d2.line(r,fill=(0,25,35,255),width=9,joint='curve'); d2.line(r,fill=(77,235,255,255),width=5,joint='curve')
            elif fi<FOCUS: d2.line(r,fill=(77,235,255,90),width=3)
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',17)
small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',15)
pz={}
for fi in grids:
    Z,x0,y0,c=grids[fi]
d=ImageDraw.Draw(img)
for k,name,x,y,page in stops:
    fi={1:2,2:1,3:0}[page]
    if fi!=FOCUS: continue
    Z,x0,y0,c=grids[fi]
    i=int(round((x-x0)/c)); j=int(round((y-y0)/c))
    z=Z[i,j] if 0<=i<Z.shape[0] and 0<=j<Z.shape[1] and not np.isnan(Z[i,j]) else np.nanmedian(Z)
    q=P(x,y,z+0.5,fi)
    if k==0:
        d.ellipse([q[0]-8,q[1]-8,q[0]+8,q[1]+8],fill=(60,120,255),outline=(255,255,255),width=2)
        d.text((q[0]+12,q[1]-9),"Entrance",font=small,fill=(255,255,255),stroke_width=2,stroke_fill=(0,0,0))
    else:
        d.ellipse([q[0]-9,q[1]-9,q[0]+9,q[1]+9],fill=(200,30,20),outline=(255,220,120),width=2)
        d.text((q[0]+12,q[1]-10),"%d. %s"%(k,name),font=small,fill=(255,255,255),stroke_width=2,stroke_fill=(0,0,0))
for name,fi in FLOORS:
    if fi>FOCUS+0 and False: pass
    Z,x0,y0,c=grids[fi]
    ii,jj=np.where(~np.isnan(Z))
    best=None
    for i,j in zip(ii[::50],jj[::50]):
        q=P(x0+i*c,y0+j*c,Z[i,j],fi)
        if best is None or q[0]<best[0]: best=q
    col=(255,209,0) if fi==FOCUS else (150,140,110)
    d.text((best[0]-150,best[1]-10),name+" floor"+(" (lifted away)" if fi>FOCUS else ""),font=font,fill=col,stroke_width=2,stroke_fill=(0,0,0))
img.convert('RGB').save('/tmp/iso/peel%d.jpg'%FOCUS,quality=88)
print(W,H)
