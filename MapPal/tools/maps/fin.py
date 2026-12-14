import json
from PIL import Image, ImageDraw, ImageFont
U='/mnt/user-data/uploads/AddOns/_retired/mapwork/'
S=[s for s in json.load(open(U+'route_stops2.json')) if s[0]==329]
P=json.load(open(U+'P_329.json'))
OT,OL,OY=4266.667,-2810.417,1.041667
im=Image.open('comp2.png').convert('RGBA'); d=ImageDraw.Draw(im)
px=lambda x,y:((OL-y)/OY,(OT-x)/OY)
order=[0,1,2,3,4,5,7,6,8,9,10,11,12,13,14,15]
for a,b in zip(order,order[1:]):
    k='%d>%d'%(min(a,b),max(a,b)); p=P[k]
    pts=[px(q[0],q[1]) for q in p]
    for i in range(0,len(pts)-1):
        d.line([pts[i],pts[i+1]],fill=(60,220,255,255),width=4)
sk=Image.open(U+'icons/skull_red.png').convert('RGBA').resize((30,30)); en=Image.open(U+'icons/dungeon_icon.png').convert('RGBA').resize((36,36))
f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',15) if __import__('os').path.exists('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf') else None
for n,s in enumerate(order):
    st=S[s]; a,b=px(st[3],st[4]); ic=en if s==0 else sk
    im.alpha_composite(ic,(int(a-ic.width/2),int(b-ic.height/2)))
    lab=st[2] if s==0 else '%d. %s'%(n,st[2].split(' / ')[0])
    d.text((a+17,b-9),lab,fill='white',font=f,stroke_width=2,stroke_fill='black')
im=im.convert('RGB'); im.save('/mnt/project-files/mappal-maps/strat-rebuild-after.jpg',quality=88)
old=Image.open('/mnt/user-data/uploads/AddOns/MapPal/Maps/Stratholme.tga').convert('RGB')
c=Image.new('RGB',(2068,1060),(24,20,16)); c.paste(old,(10,26)); c.paste(im,(1034,26)); dd=ImageDraw.Draw(c)
f2=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',18) if f else None
dd.text((14,3),'Now: game minimap picture (roofs, no walkable areas)',fill=(255,210,0),font=f2); dd.text((1038,3),'Rebuilt: walkable streets with game floor textures, surroundings dimmed, real walking route',fill=(255,210,0),font=f2)
c.save('/mnt/project-files/mappal-maps/strat-rebuild-before-after.jpg',quality=85)
