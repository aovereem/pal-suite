import json, subprocess, sys
M='/mnt/project-files/AddOns/MapPal/Maps/'
J={
 'Deadmines':(36,dict(z=['R_DMines_Z.npz'],tex=['Deadmines'],frame=[186.833,-338.417,0.609375],pages=[1])),
 'RazorfenKraul':(47,dict(z=['R_RFK_Z.npz'],tex=['RazorfenKraul'],frame=[2402.891,2040.673,0.63208],pages=[1])),
 'RazorfenDowns':(129,dict(z=['R_RFD_Z.npz'],tex=['RazorfenDowns'],frame=[2714.792,1125.11,0.487061],pages=[1])),
 'SM_Graveyard':(189,dict(z=['R_SM1_Z.npz'],tex=['SM_Graveyard'],frame=[2047.5,1495.0,0.522461],pages=[1])),
 'SM_Library':(189,dict(z=['R_SM4_Z.npz'],tex=['SM_Library'],frame=[375.0,-130.0,0.341797],pages=[2])),
 'SM_Armory':(189,dict(z=['R_SM2_Z.npz'],tex=['SM_Armory'],frame=[2010.0,-135.0,0.478516],pages=[3])),
 'SM_Cathedral':(189,dict(z=['R_SM3_Z.npz'],tex=['SM_Cathedral'],frame=[1250.0,1617.5,0.444336],pages=[4])),
 'DireMaul_East':(429,dict(z=['R_DME0_Z.npz','R_DME1_Z.npz'],tex=['DireMaul_East_Lower','DireMaul_East_Upper'],frame=[438.395,-140.891,0.692139],pages=[2,1])),
 'DireMaul_North':(429,dict(z=['R_DMN_Z.npz'],tex=['DireMaul_North'],frame=[938.49,620.024,0.744873],pages=[3])),
 'DireMaul_West':(429,dict(z=['R_DMW0_Z.npz','R_DMW1_Z.npz'],tex=['DireMaul_West_Lower','DireMaul_West_Upper'],frame=[495.045,977.33,0.812256],pages=[5,4])),
}
name=sys.argv[1]; iid,c=J[name]
c['tex']=[M+t+'.tga' for t in c['tex']]
subprocess.run(['python3','/mnt/project-files/AddOns/MapPal/tools/maps/iso/floors3d.py','/tmp/f3d',name,'/tmp/f3d/out2','/tmp/f3d/out2/%s.lua'%name,str(iid),json.dumps(c)],check=True)
