import json, subprocess, sys
M='/mnt/project-files/AddOns/MapPal/Maps/'
J={
 'Stockade':(34,dict(z=['R_Stockade_Z.npz'],tex=['Stockade'],frame=[274.391,155.198,0.30127],pages=[1])),
 'BlackfathomDeeps':(48,dict(z=['R_BFD_Z.npz'],tex=['BlackfathomDeeps'],frame=[-23.218,429.132,0.896484],pages=[1])),
 'WailingCaverns':(43,dict(z=['R_WC_Z.npz'],tex=['WailingCaverns'],frame=[357.93,543.0,0.895752],pages=[1])),
 'Maraudon':(349,dict(z=['R_Maraudon_Z.npz'],tex=['Maraudon'],frame=[1173.138,493.126,1.305176],pages=[1])),
 'Uldaman':(70,dict(z=['R_Uldaman_Z.npz'],tex=['Uldaman'],frame=[188.805,531.293,0.547119],pages=[1])),
 'BlackrockDepths':(230,dict(z=['R_BRD_Z.npz'],tex=['BlackrockDepths'],frame=[1490.672,327.352,1.208984],pages=[1])),
 'Gnomeregan':(90,dict(z=['R_Gnomer0_Z.npz','R_Gnomer1_Z.npz','R_Gnomer2_Z.npz'],tex=['Gnomeregan_Lower','Gnomeregan_Middle','Gnomeregan_Upper'],frame=[-164.722,760.99,0.88623],pages=[3,2,1])),
 'SunkenTemple':(109,dict(z=['R_ST0_Z.npz','R_ST1_Z.npz','R_ST2_Z.npz'],tex=['SunkenTemple_Lower','SunkenTemple_Middle','SunkenTemple_Upper'],frame=[-262.241,318.668,0.44165],pages=[3,2,1])),
 'ShadowfangKeep':(33,dict(z=['R_SFK0_Z.npz','R_SFK1_Z.npz','R_SFK2_Z.npz'],tex=['ShadowfangKeep_Lower','ShadowfangKeep_Middle','ShadowfangKeep_Upper'],frame=[-48.674,2339.574,0.272461],pages=[3,2,1])),
}
name=sys.argv[1]; iid,c=J[name]
c['tex']=[M+t+'.tga' for t in c['tex']]
subprocess.run(['python3','/mnt/project-files/AddOns/MapPal/tools/maps/iso/floors3d.py','/tmp/f3d',name,'/tmp/f3d/out','/tmp/f3d/out/%s.lua'%name,str(iid),json.dumps(c)],check=True)
