import math, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
U='/mnt/user-data/uploads/AddOns/MapPal/Maps/'
names=['Upper','Middle','Lower']
imgs=[Image.open(U+'Scholomance_%s.tga'%n).convert('RGBA') for n in names]
rows=[l.rstrip('\n').split('\t') for l in open('/tmp/scholo.tsv')]
pages={int(r[1]):(float(r[3]),float(r[4]),float(r[5]),float(r[7]),float(r[8])) for r in rows if r[0]=='PAGE'}
stops=[(int(r[1]),r[2],float(r[3]),float(r[4]),int(r[5])) for r in rows if r[0]=='STOP']
legs=[[tuple(map(float,p.split(','))) for p in r[2].split(';')] for r in rows if r[0]=='LEG']
top,left,ypp=pages[1][0],pages[1][1],pages[1][2]
def pix(x,y): return ((left-y)/ypp,(top-x)/ypp)
# content bbox: pixels that differ from the background colour of the corner
bb=None
for im in imgs:
    bgc=im.getpixel((2,2))
    px=im.load(); w,h=im.size
    m=Image.new('L',im.size,0); mp=m.load()
    for yy in range(0,h,2):
        for xx in range(0,w,2):
            c=px[xx,yy]
            if abs(c[0]-bgc[0])+abs(c[1]-bgc[1])+abs(c[2]-bgc[2])>40: mp[xx,yy]=255
    b=m.getbbox()
    bb=b if bb is None else (min(bb[0],b[0]),min(bb[1],b[1]),max(bb[2],b[2]),max(bb[3],b[3]))
x0,y0,x1,y1=bb; x0-=10;y0-=10;x1+=10;y1+=10
cw,ch=x1-x0,y1-y0
S=1.0; ANG=math.radians(35); SQ=0.5; GAP=330
def proj(px_,py_,lev):
    # centre, rotate, squash, lift by level
    cx,cy=px_-(x0+cw/2),py_-(y0+ch/2)
    rx=cx*math.cos(ANG)-cy*math.sin(ANG); ry=cx*math.sin(ANG)+cy*math.cos(ANG)
    return rx*S, ry*S*SQ-lev*GAP
corners=[proj(a,b,l) for a in (x0,x1) for b in (y0,y1) for l in (0,2)]
minx=min(c[0] for c in corners)-60; maxx=max(c[0] for c in corners)+260
miny=min(c[1] for c in corners)-60; maxy=max(c[1] for c in corners)+60
W,H=int(maxx-minx),int(maxy-miny)
out=Image.new('RGBA',(W,H),(14,12,10,255))
def P(px_,py_,lev): a,b=proj(px_,py_,lev); return (a-minx,b-miny)
# levels: 0 lower, 1 middle, 2 upper; z refs from the route
refs={0:None,1:None,2:None}
zs={0:[],1:[],2:[]}
def floor_of(z): return 2 if z>=108.2 else (1 if z>=77.2 else 0)
for L in legs:
    for p in L: zs[floor_of(p[2])].append(p[2])
for k in zs: refs[k]=sorted(zs[k])[len(zs[k])//2] if zs[k] else None
if refs[0] is None: refs[0]=refs[1]-25
print(refs)
def level(z):
    return 2-0 if z>=108.2 else (1 if z>=77.2 else 0)
def level_old(z):
    pts=sorted((refs[k],k) for k in refs)
    if z<=pts[0][0]: return pts[0][1]
    for (za,ka),(zb,kb) in zip(pts,pts[1:]):
        if z<=zb: return ka+(kb-ka)*(z-za)/(zb-za)
    return pts[-1][1]
# affine for each sheet: output -> source (PIL wants inverse)
def sheet(im,lev,alpha):
    crop=im.crop((x0,y0,x1,y1))
    # forward: src (sx,sy) -> out: proj(sx+x0, sy+y0, lev) - (minx,miny)
    c,s=math.cos(ANG),math.sin(ANG)
    # out = A*(src - ctr) + t ; A = [[c,-s],[s*SQ,c*SQ]]
    a11,a12,a21,a22=c,-s,s*SQ,c*SQ
    tx=-minx; ty=-lev*GAP-miny
    det=a11*a22-a12*a21
    i11,i12,i21,i22=a22/det,-a12/det,-a21/det,a11/det
    # src = inv*(out - t) + ctr ; ctr in crop coords = (cw/2,ch/2)
    A=i11; B=i12; C=-(i11*tx+i12*ty)+cw/2
    D=i21; E=i22; F=-(i21*tx+i22*ty)+ch/2
    t=crop.transform((W,H),Image.AFFINE,(A,B,C,D,E,F),resample=Image.BILINEAR)
    # fade the plain background to transparent
    bgc=im.getpixel((2,2))
    px=t.load()
    for yy in range(H):
        for xx in range(W):
            p=px[xx,yy]
            if p[3]==0: continue
            if abs(p[0]-bgc[0])+abs(p[1]-bgc[1])+abs(p[2]-bgc[2])<=40 or abs(p[0]-40)+abs(p[1]-33)+abs(p[2]-26)<=14: px[xx,yy]=(0,0,0,0)
            else: px[xx,yy]=(p[0],p[1],p[2],alpha)
    # a soft shadow under the sheet
    sh=Image.new('RGBA',(W,H),(0,0,0,0)); sh.putalpha(t.split()[3].point(lambda v: 150 if v else 0))
    sh=sh.filter(ImageFilter.GaussianBlur(6))
    return t,sh
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',17)
small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',15)
d=ImageDraw.Draw(out)
# route segments by level band
segs=[]
for li,L in enumerate(legs):
    for a,b in zip(L,L[1:]):
        la,lb=level(a[2]),level(b[2])
        segs.append((min(la,lb),li,P(*pix(a[0],a[1]),la),P(*pix(b[0],b[1]),lb)))
for lev,img_i in ((0,2),(1,1),(2,0)):
    t,sh=sheet(imgs[img_i],lev,235)
    out.alpha_composite(sh,(8,10)); out.alpha_composite(t)
    d=ImageDraw.Draw(out)
    # floor name at the sheet's left corner
    lx,ly=P(x0,y0+ch/2,lev)
    for sg in segs:
        if lev<=sg[0]<lev+1 or (lev==2 and sg[0]>=2):
            d.line([sg[2],sg[3]],fill=(0,25,35,200),width=9)
    for sg in segs:
        if lev<=sg[0]<lev+1 or (lev==2 and sg[0]>=2):
            d.line([sg[2],sg[3]],fill=(77,235,255,255),width=5)
    for k,name,x,y,pg in stops:
        if {1:2,2:1,3:0}[pg]!=lev: continue
        q=P(*pix(x,y),lev)
        if k==0:
            d.ellipse([q[0]-8,q[1]-8,q[0]+8,q[1]+8],fill=(60,120,255),outline=(255,255,255),width=2)
            d.text((q[0]+12,q[1]-9),"Entrance",font=small,fill=(255,255,255),stroke_width=2,stroke_fill=(0,0,0))
        else:
            d.ellipse([q[0]-9,q[1]-9,q[0]+9,q[1]+9],fill=(200,30,20),outline=(255,220,120),width=2)
            d.text((q[0]+12,q[1]-10),"%d. %s"%(k,name),font=small,fill=(255,255,255),stroke_width=2,stroke_fill=(0,0,0))
# floor names on the right edge of each sheet
for lev,n in ((0,'Lower floor'),(1,'Middle floor'),(2,'Upper floor')):
    pts=[P(a,b,lev) for a in (x0,x1) for b in (y0,y1)]
    rx=max(p[0] for p in pts); ry=sorted(pts,key=lambda p:-p[0])[0][1]
    d.text((rx+12,ry-12),n,font=font,fill=(255,209,0),stroke_width=2,stroke_fill=(0,0,0))
out.convert('RGB').save('/tmp/iso/scholo-iso.jpg',quality=88)
print(W,H)
