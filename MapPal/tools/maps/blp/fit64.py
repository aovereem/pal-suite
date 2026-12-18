import json, numpy as np
from PIL import Image
U='/mnt/user-data/uploads/AddOns/_retired/'
R={'AQ400':(-7867.909,2261.065,1.451172),'AQ401':(-7867.909,2261.065,1.451172),'BFD':(-23.218,429.132,0.896484),'BRD':(1490.672,327.352,1.208984),
'BWL0':(-7311.039,-811.252,0.516357),'BWL1':(-7311.039,-811.252,0.516357),'DME0':(438.395,-140.891,0.692139),'DME1':(438.395,-140.891,0.692139),
'DMN':(938.49,620.024,0.744873),'DMW0':(495.045,977.33,0.812256),'DMW1':(495.045,977.33,0.812256),
'Gnomer0':(-164.722,760.99,0.88623),'Gnomer1':(-164.722,760.99,0.88623),'Gnomer2':(-164.722,760.99,0.88623),
'MC':(1410.141,-277.708,0.95874),'Maraudon':(1173.138,493.126,1.305176),'Naxx':(3603.829,-2868.118,1.16748),'NaxxF':(3790.121,-5022.711,0.350098),
'Ony':(79.695,29.177,0.308594),'SFK0':(-48.674,2339.574,0.272461),'SFK1':(-48.674,2339.574,0.272461),'SFK2':(-48.674,2339.574,0.272461),
'SM1':(1976.201,1446.882,0.462891),'SM2':(1996.801,-114.578,0.472412),'SM3':(1223.051,1592.182,0.454102),'SM4':(364.182,-127.703,0.320801),
'ST0':(-262.241,323.918,0.446777),'ST1':(-262.241,323.918,0.446777),'ST2':(-262.241,323.918,0.446777),'Stockade':(274.391,155.198,0.30127),
'Uldaman':(188.805,531.293,0.547119),'WC':(357.93,543.0,0.895752),'RFC':(17.742,302.027,0.426758),
'Alcaz0':(-8710.304,3014.928,0.220703),'Alcaz1':(-8710.304,3014.928,0.220703),'Thanes':(398.188,239.704,0.501953),
'BRS0':None,'BRS1':None,'BRS2':None}
L={}
for l in open('/tmp/ev/frames.txt'):
    p=l.split(); L[p[2]]=tuple(map(float,p[3:6]))
groups={'AQ40':(['AQ400','AQ401'],['AQTemple_Lower','AQTemple_Upper']),'BWL':(['BWL0','BWL1'],['BlackwingLair_Lower','BlackwingLair_Upper']),
'DME':(['DME0','DME1'],['DireMaul_East_Lower','DireMaul_East_Upper']),'DMW':(['DMW0','DMW1'],['DireMaul_West_Lower','DireMaul_West_Upper']),
'Gn':(['Gnomer0','Gnomer1','Gnomer2'],['Gnomeregan_Lower','Gnomeregan_Middle','Gnomeregan_Upper']),
'SFK':(['SFK0','SFK1','SFK2'],['ShadowfangKeep_Lower','ShadowfangKeep_Middle','ShadowfangKeep_Upper']),
'ST':(['ST0','ST1','ST2'],['SunkenTemple_Lower','SunkenTemple_Middle','SunkenTemple_Upper']),
'BRS':(['BRS0','BRS1','BRS2'],['BlackrockSpire_Lower','BlackrockSpire_Middle','BlackrockSpire_Upper']),
'SM':(['SM1','SM2','SM3','SM4'],['SM_Graveyard','SM_Library','SM_Armory','SM_Cathedral']),
'Alcaz':(['Alcaz0','Alcaz1'],['AlcazPrison_Lower','AlcazPrison_Upper'])}
single={'BFD':'BlackfathomDeeps','BRD':'BlackrockDepths','DMN':'DireMaul_North','MC':'MoltenCore','Maraudon':'Maraudon','Naxx':'Naxxramas','NaxxF':'Naxxramas_Frostwyrm',
'Ony':'OnyxiasLair','Stockade':'Stockade','Uldaman':'Uldaman','WC':'WailingCaverns','RFC':'RagefireChasm','Thanes':'HallOfThanes'}
R['BRS0']=R['BRS1']=R['BRS2']=(242.699,-156.558,0.462891)  # placeholder, fixed below from json
def load_new(k):
    f=U+'mapwork/t64/'+k+('.tga' if k=='Thanes' else '.png'); return Image.open(f).convert('RGBA')
def fit(k,live):
    im=load_new(k); Nt,Nl,Ny=R[k]; Lt,Ll,Ly=L[live]
    s=Ly/Ny
    return im.transform((1024,1024),Image.AFFINE,(s,0,(Nl-Ll)/Ny,0,s,(Nt-Lt)/Ny),resample=Image.BICUBIC,fillcolor=None)
def old(live): return Image.open(U+'flat_tga_2026-12-15/'+live+'.tga').convert('RGBA')
def score(a,b):
    A=np.asarray(a.convert('L').resize((256,256)),float); B=np.asarray(b.convert('L').resize((256,256)),float)
    return -np.abs(A-B).mean()
pairs=[]
for g,(ks,ls) in groups.items():
    import itertools
    best=None
    for perm in itertools.permutations(ls):
        sc=sum(score(fit(k,l),old(l)) for k,l in zip(ks,perm))
        if best is None or sc>best[0]: best=(sc,perm)
    pairs+=list(zip(ks,best[1])); print(g,best[1])
pairs+=list(single.items())
json.dump(pairs,open('pairs.json','w'))
for k,l in pairs:
    n=fit(k,l); n.save('out/'+l+'.png')
    print(k,l,round(score(n,old(l)),1))
