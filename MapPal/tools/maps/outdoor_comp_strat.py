import numpy as np
from PIL import Image, ImageFilter
U='/mnt/user-data/uploads/AddOns/'
old=np.asarray(Image.open(U+'MapPal/Maps/Stratholme.tga').convert('RGB'),np.float32)
pl=np.asarray(Image.open(U+'_retired/mapwork/strat/S10.tga').convert('RGB'),np.float32)
re=np.asarray(Image.open(U+'_retired/mapwork/strat/S10_real.png').convert('RGB'),np.float32)
T,L,Y=4177.443,-2837.333,1.076172; OT,OL,OY=4266.667,-2810.417,1.041667
N=1024; r,cc=np.mgrid[0:N,0:N]
x=OT-(r+.5)*OY; y=OL-(cc+.5)*OY          # old frame pixel -> world
nr=((T-x)/Y).astype(int); nc=((L-y)/Y).astype(int)
ok=(nr>=0)&(nr<N)&(nc>=0)&(nc<N); nr=np.clip(nr,0,N-1); nc=np.clip(nc,0,N-1)
P=pl[nr,nc]; R=re[nr,nc]
bg=pl[2,2]; walk=(np.abs(P-bg).sum(2)>6)&ok
tex=(np.abs(R-P).sum(2)>6)&walk
walk&=tex|((np.abs(y+3380)<22)&(x>3330)&(x<3480))
grey=old.mean(2,keepdims=True)
out=(old*0.55+grey*0.45)*0.45             # surroundings: game minimap, dimmed and muted
tw=walk&~tex
out[tw]=old[tw]*0.85
out[tex]=R[tex]
m=Image.fromarray((walk*255).astype(np.uint8)); e=np.asarray(m.filter(ImageFilter.MaxFilter(5)))>0
out[e&~walk]=[18,14,10]
o=Image.fromarray(np.clip(out,0,255).astype(np.uint8)); o.save('comp2.png')
a=Image.fromarray(old.astype(np.uint8)).resize((640,640)); b=o.resize((640,640))
im=Image.new('RGB',(1290,640),'white');im.paste(a,(0,0));im.paste(b,(650,0));im.save('ba3.jpg',quality=88)
