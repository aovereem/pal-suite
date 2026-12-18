import sys, math, numpy as np
sys.path.insert(0,'.')
from casc import Casc
import wmo
D,CFG=sys.argv[1],sys.argv[2]; PX,PY,R=float(sys.argv[3]),float(sys.argv[4]),float(sys.argv[5])
FD,CX,CY,CZ,YAW=111490,141.7,105.7,148.1,1.0
c=Casc(D,CFG); n,gf=wmo.root_groups(c,FD)
th=math.radians(YAW+180); ct,st=math.cos(th),math.sin(th)
for gi,f in enumerate(gf):
    v,t=wmo.group_tris(c,f)
    if not t: continue
    V=np.array(v,dtype=np.float64)
    V=np.stack([CX+V[:,0]*ct-V[:,1]*st, CY+V[:,0]*st+V[:,1]*ct, CZ+V[:,2]],1)
    for a,b,cc,fl,mat in t:
        P=V[[a,b,cc]]; cen=P.mean(0)
        if (cen[0]-PX)**2+(cen[1]-PY)**2>R*R or not (74<cen[2]<86): continue
        nrm=np.cross(P[1]-P[0],P[2]-P[0]); l=np.linalg.norm(nrm)
        if l<1e-9: continue
        nz=nrm[2]/l
        if nz>0.3: print('g%d %.1f %.1f %.2f nz%.2f fl%d'%(gi,cen[0],cen[1],cen[2],nz,fl))
