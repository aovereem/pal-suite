import json,re
P=json.load(open('fdj_pos.json'))
src=open('/mnt/project-files/AddOns/MapPal/DungeonMap.lua',encoding='utf-8').read()
def frame(id):
    m=re.search(r'\n\t\[%d\] = \{\n(.*?)\n\t\},\n'%id,src,re.S).group(1)
    t=re.search(r'top = ([-\d.]+), left = ([-\d.]+), ypp = ([-\d.]+)',m); return [float(v) for v in t.groups()]
ALIAS={"Magmatus":"Infurnus / Magmatus","Deathless Marrow":"Deathless Guardians / Deathless Marrow",
 '\\"Pyromancer\\" Braxton':'\\"Pyromancer\\" Braxton',"War Handler Ashka":"Handler Ashka / War Handler Ashka",
 "Overlord Mugg":"Overseer Mugg / Overlord Mugg","Izha'Rel and Tor'Rel":"Tor'Rel"}
MAPS=[(3039,"Krol'dok Stronghold","Krol'dok Stronghold"),(3001,"Shaper's Terrace","The Shaper's Terrace"),(2970,"The Drowned City","The Drowned City"),
 (2974,"Blackmaw Hold","Blackmaw Hold"),(2998,"Excavation Site: Wetlands","Excavation Site: Wetlands"),(3065,"Hall of Thanes","Hall of Thanes"),
 (2999,"Ruins of Lordaeron","Ruins of Lordaeron"),(2959,"City of Dalaran","City of Dalaran"),(2994,"Alcaz Prison","Alcaz Island Prison")]
Z={"Faldrim Anvilmar":501.5,"Magmatus":486,"Plunder":500,"Durgen Dirgehammer":500.5,"Witherfang":62,"The Baron":61.5,"Viktor the Vile":62.2,
 "The Abandoned":61.5,"Bjork":62,"Rath'mael":61.5,"Lordaeron Captain":60.5,"Overseer Wrex":13,"The Questioner":13,"Tidemistress Ca'zass":17.2,
 "Katerina the Cleaner":5.8,"Blazeroar":5.8}
PAGE={"Tidemistress Ca'zass":1,"Overseer Wrex":2,"The Questioner":2,"Katerina the Cleaner":2,"Blazeroar":2}
NOTE={}
for n in ["Atrexis the Grave Knight","Lyn the Ignored"]: NOTE[n]="Approximate spot, in the sewers below"
for n,f,x,y in P["Blackmaw Hold"]:
    if f>=2: NOTE[n]="Approximate spot, in the caves below"
out=["-- Forever's own dungeons: boss spots { x, y [, page], z = ground height, note = tooltip line }. From ForeverDungeonJournal's",
"-- measured map calibration (Systems/DungeonPosition.lua, world -> its map), inverted to world yards; positions only, none of its files.",
"-- Approximate: its pins are hand-placed on its own maps.","DM.BOSSGUESS = {"]
for id,fk,title in MAPS:
    top,left,ypp=frame(id)
    out.append("\t[%d] = { -- %s"%(id,title))
    for n,f,x,y in P[fk]:
        if n=="Entrance": continue
        key=ALIAS.get(n,n)
        row=(top-x)/ypp; col=(left-y)/ypp
        if not (0<=row<=1024 and 0<=col<=1024): print("OFF MAP",id,n,row,col); continue
        parts=["%.1f"%x,"%.1f"%y]
        if n in PAGE: parts.append(str(PAGE[n]))
        if n in Z: parts.append("z = %s"%Z[n])
        if n in NOTE: parts.append('note = "%s"'%NOTE[n])
        out.append('\t\t["%s"] = { %s },'%(key,", ".join(parts)))
    out.append("\t},")
out.append("}")
open('block.lua','w').write("\n".join(out)+"\n")
