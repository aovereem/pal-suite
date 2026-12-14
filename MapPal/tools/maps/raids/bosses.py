import json,re,sys
d=json.load(open('raw.json')); ct=d['ct']
R={
409:("Molten Core",(1091.9,-467.0,-105.1),["Lucifron","Magmadar","Gehennas","Garr","Shazzrah","Baron Geddon","Golemagg the Incinerator","Sulfuron Harbinger",("Majordomo Executus",758.1,-1176.1,-118.6),("Ragnaros",838.5,-829.8,-232.0)]),
249:("Onyxia's Lair",(30.9,-54.1,-5.0),["Onyxia"]),
469:("Blackwing Lair",(-7672.3,-1107.1,396.7),["Razorgore the Untamed","Vaelastrasz the Corrupt","Broodlord Lashlayer","Firemaw","Ebonroc","Flamegor","Chromaggus",("Nefarian","@Lord Victor Nefarius")]),
309:("Zul'Gurub",(-11916.6,-1243.5,92.5),["High Priestess Jeklik","High Priest Venoxis","High Priestess Mar'li","Bloodlord Mandokir",("Edge of Madness",-11887.0,-1890.0,64.0),("Gahz'ranka",-11688.0,-1737.0,10.0),"High Priest Thekal",("High Priestess Arlokk",-11560.0,-1628.0,41.0),"Jin'do the Hexxer","Hakkar"]),
509:("Ruins of Ahn'Qiraj",(-8436.5,1519.2,31.9),["Kurinnaxx","General Rajaxx","Moam","Buru the Gorger","Ayamiss the Hunter","Ossirian the Unscarred"]),
531:("Temple of Ahn'Qiraj",(-8221.4,2014.3,129.1),["The Prophet Skeram",("Bug Trio","@Lord Kri"),"Battleguard Sartura","Fankriss the Unyielding","Viscidus","Princess Huhuran",("Twin Emperors","@Vek Twins Trigger"),("Ouro","@Ouro Spawner"),("C'Thun","@Eye of C'Thun")]),
533:("Naxxramas",(3005.9,-3435.0,293.9),["Anub'Rekhan","Grand Widow Faerlina","Maexxna","Noth the Plaguebringer","Heigan the Unclean","Loatheb","Instructor Razuvious","Gothik the Harvester",("The Four Horsemen","@Highlord Mograine"),"Patchwerk","Grobbulus","Gluth","Thaddius",("Sapphiron",3521.5,-5236.8,137.6),"Kel'Thuzad"]),
}
byname={}
for e,v in ct.items(): byname.setdefault(v[0],[]).append(int(e))
out={}
for mid,(nm,ent,L) in R.items():
    sp=d['sp'][str(mid)]; res=[]
    for b in L:
        if isinstance(b,tuple) and len(b)==4: res.append({'name':b[0],'x':b[1],'y':b[2],'z':b[3],'entry':None,'hand':True}); continue
        label,src=(b[0],b[1][1:]) if isinstance(b,tuple) else (b,b)
        ids=byname.get(src,[]); hit=[s for s in sp if s[0] in ids]
        if not hit: print('MISSING',mid,src); continue
        h=hit[0]; res.append({'name':label,'x':h[1],'y':h[2],'z':h[3],'entry':h[0]})
    out[mid]={'name':nm,'ent':ent,'bosses':res}
json.dump(out,open('raids.json','w'),indent=0)
for mid,v in out.items():
    json.dump([['Entrance']+list(v['ent'])]+[[b['name'],b['x'],b['y'],b['z']] for b in v['bosses']],open('sp_%d.json'%mid,'w'))
    print(mid,len(v['bosses']))
