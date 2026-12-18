import json, subprocess, sys
M='/mnt/project-files/AddOns/MapPal/Maps/'
J={
 'MoltenCore':(409,dict(z=['R_MC_Z.npz'],tex=['MoltenCore'],frame=[1409.391,-277.708,0.95874],pages=[1])),
 'OnyxiasLair':(249,dict(z=['R_Ony_Z.npz'],tex=['OnyxiasLair'],frame=[77.695,26.177,0.305664],pages=[1])),
 'BlackwingLair':(469,dict(z=['R_BWL0_Z.npz','R_BWL1_Z.npz'],tex=['BlackwingLair_Lower','BlackwingLair_Upper'],frame=[-7314.789,-813.502,0.512695],pages=[1,2])),
 'AQTemple':(531,dict(z=['R_AQ400_Z.npz','R_AQ401_Z.npz'],tex=['AQTemple_Lower','AQTemple_Upper'],frame=[-7873.909,2257.065,1.445312],pages=[1,2])),
 'Naxxramas':(533,dict(z=['R_Naxx_Z.npz'],tex=['Naxxramas'],frame=[3602.329,-2868.118,1.164551],pages=[1])),
 'Naxxramas_Frostwyrm':(533,dict(z=['R_NaxxF_Z.npz'],tex=['Naxxramas_Frostwyrm'],frame=[3790.121,-5022.711,0.350098],pages=[2])),
}
name=sys.argv[1]; iid,c=J[name]
c['tex']=[M+t+'.tga' for t in c['tex']]
subprocess.run(['python3','/mnt/project-files/AddOns/MapPal/tools/maps/iso/floors3d.py','/tmp/f3d',name,'/tmp/f3d/out3','/tmp/f3d/out3/%s.lua'%name,str(iid),json.dumps(c)],check=True)
