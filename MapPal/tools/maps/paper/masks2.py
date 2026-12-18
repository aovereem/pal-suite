import numpy as np, json
from PIL import Image
P='/mnt/user-data/uploads/AddOns/_retired/mapwork/paper/'
A=json.load(open('/mnt/project-files/AddOns/MapPal/tools/maps/paper/uimap_assign.json'))
files={u:P+(f'uis{u}.jpg' if u in ('306','307','308','309') else f'ui{u}.jpg') for u in A if not u.startswith('_') and u not in ('242','243')}
imgs={u:np.asarray(Image.open(f).convert('RGB'),dtype=np.int16) for u,f in files.items()}
med=np.median(np.stack(list(imgs.values())),axis=0)
GW,GH=80,54
out={}
for u,a in imgs.items():
    d=np.abs(a-med).sum(2)>60
    m=np.zeros((GH,GW),bool)
    for j in range(GH):
        for i in range(GW):
            c=d[int(j*668/GH):int((j+1)*668/GH), int(i*1002/GW):int((i+1)*1002/GW)]
            m[j,i]=c.mean()>0.55
    m[:3,:]=0; m[-3:,:]=0; m[:,:3]=0; m[:,-3:]=0
    # drop specks: keep cells with >=3 solid neighbours
    n=sum(np.roll(np.roll(m,dj,0),di,1) for dj in(-1,0,1) for di in(-1,0,1))
    m&=n>=4
    h=m.copy()
    for dj in range(-2,3):
        for di in range(-2,3):
            h|=np.roll(np.roll(m,dj,0),di,1)
    out[u]=[''.join('1' if x else '0' for x in row) for row in h]
json.dump(out,open('masks.json','w'))
