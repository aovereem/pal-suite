from PIL import Image, ImageDraw
rows=[l.split(' ',6) for l in open('fd.tsv').read().splitlines()]
LIFT,PEEL=40,420
def off(f,fi):
    dy=-(f-1)*LIFT
    if f>fi: return dy-PEEL,0.22,1
    if f<fi: return dy,1,0.45
    return dy,1,1
panels=[]
for ai,fi in ((1,2),(3,2),(2,1),(4,3)):
    im=Image.new('RGBA',(1024,1024),(18,15,13,255))
    for f in (1,2,3):
        t=Image.open('out/Scholomance_F%d_A%d.png'%(f-1,ai-1)).convert('RGBA')
        dy,al,dim=off(f,fi)
        r,g,b,a=t.split()
        if dim<1: r,g,b=[c.point(lambda v:int(v*dim)) for c in (r,g,b)]
        if al<1: a=a.point(lambda v:int(v*al))
        t=Image.merge('RGBA',(r,g,b,a))
        im.alpha_composite(t,(0,int(dy)))
    d=ImageDraw.Draw(im)
    pts={}
    for r in rows:
        if r[0]=='R' and int(r[1])==ai and int(r[2])==fi:
            pts.setdefault(r[6],[]).append((float(r[4]),float(r[5])))
    for k,p in pts.items():
        for (x1,y1),(x2,y2) in zip(p,p[1:]):
            if abs(y2-y1)<60: d.line((x1,y1,x2,y2),fill=(77,235,255,200),width=3)
    for r in rows:
        if r[0]=='S' and int(r[1])==ai and int(r[2])==fi:
            x,y=float(r[4]),float(r[5]); d.ellipse((x-9,y-9,x+9,y+9),fill=(240,200,40)); d.text((x+11,y-8),r[6],fill=(255,255,120),font_size=22) if hasattr(d,'text') else None
    for r in rows:
        if r[0]=='B' and int(r[1])==ai and int(r[2])==fi and int(r[3])<=fi:
            x,y=float(r[4]),float(r[5]); d.ellipse((x-6,y-6,x+6,y+6),fill=(220,40,40)); d.text((x+8,y-6),r[6][:14],fill=(255,255,255))
    panels.append(im.resize((640,640)))
out=Image.new('RGB',(1280,1280))
for i,p in enumerate(panels): out.paste(p,((i%2)*640,(i//2)*640))
out.save('fprev.jpg',quality=85)
