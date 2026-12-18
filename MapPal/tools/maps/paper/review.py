import json,re
from PIL import Image, ImageDraw, ImageFont
P='/mnt/user-data/uploads/AddOns/_retired/mapwork/paper/'
src=open('/mnt/project-files/AddOns/MapPal/DungeonMap.lua').read()
blocks=re.split(r'\n\t\[(\d+)\] = \{', src[src.index('DM.MAPS = {'):])
spots={}
for i in range(1,len(blocks),2):
    mid=int(blocks[i]); body=blocks[i+1]
    if mid in spots: continue
    L=[]
    for m in re.finditer(r'\{ "([^"]+)", (-?[\d.]+), (-?[\d.]+)(, "(\w+)")?', body):
        if m.group(5) in ('stairs','link') : continue
        if 'Stairs' in m.group(1) or 'Ramp' in m.group(1): continue
        L.append((m.group(1),float(m.group(2)),float(m.group(3))))
    spots[mid]=L
json.dump(spots,open('spots.json','w'))
A=json.load(open('/mnt/project-files/AddOns/MapPal/tools/maps/paper/uimap_assign.json'))
M=json.load(open('masks.json'))
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',11)
def on(u,U,V):
    i,j=int(U/1002*80),int(V/668*54)
    return 0<=i<80 and 0<=j<54 and M[u][j][i]=='1'
tiles=[]
for u,m in M.items():
    mid,r=A[u]; r=[float(x) for x in r.split()]; mnx,mny,mxx,mxy=r[4],r[5],r[7],r[8]
    im=Image.open(P+(f'uis{u}.jpg' if u in ('306','307','308','309') else f'ui{u}.jpg')).convert('RGB')
    d=ImageDraw.Draw(im)
    for j,row in enumerate(m):
        for i,c in enumerate(row):
            if c=='1': d.rectangle([i*1002/80,j*668/54,(i+1)*1002/80,(j+1)*668/54],outline=(0,90,0))
    for name,x,y in spots.get(str(mid),spots.get(mid,[])):
        if not(mnx<=x<=mxx and mny<=y<=mxy): continue
        U=(mxy-y)/(mxy-mny)*1002; V=(mxx-x)/(mxx-mnx)*668
        ok=on(u,U,V); col=(0,255,0) if ok else (255,0,0)
        d.ellipse([U-6,V-6,U+6,V+6],outline=col,width=3)
        if ok: d.text((U+7,V-6),name[:14],font=font,fill=(255,255,0),stroke_width=2,stroke_fill=(0,0,0))
    d.text((40,80),f'ui{u} map{mid}',font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',22),fill=(255,255,255),stroke_width=3,stroke_fill=(0,0,0))
    tiles.append(im)
for s in range(0,len(tiles),6):
    g=tiles[s:s+6]; W=Image.new('RGB',(1002*2,668*3))
    for k,im in enumerate(g): W.paste(im,((k%2)*1002,(k//2)*668))
    W.resize((1503,1503)).save(f'/tmp/pw/rev{s//6}.jpg',quality=85)
print(len(tiles))
