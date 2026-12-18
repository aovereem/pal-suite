import json,sys
G=json.loads(open(sys.argv[1]).read())
A={"Detention Block","Halls of the Law","East Garrison","Ring of the Law","Dark Iron Highway","Shadowforge City","West Garrison","Hall of Crafting"}
B={"East Garrison","Ring of the Law","Shrine of Thaurissan","Shadowforge City","West Garrison","The Grim Guzzler","The Domicile","The Black Vault","Hall of Crafting","Chamber of Enchantment","Mold Foundry","The Molten Bridge","The Lyceum","The Iron Hall","The Imperial Seat","The Manufactory","Summoners' Tomb","The Molten Core"}
out={1:[],2:[]}
for name,(a,b,c,d,e,f) in G:
    name=name.strip()
    box=[round(-d),round(-a),round(-e),round(-b)]  # xmin,xmax,ymin,ymax
    if name in A: out[1].append(box)
    if name in B: out[2].append(box)
json.dump(out,open('brd_boxes.json','w'))
S=[s for s in json.load(open('/mnt/project-files/AddOns/MapPal/tools/maps/route_stops.json')) if s[0]==230]
def inn(bs,x,y): return any(b[0]<=x<=b[1] and b[2]<=y<=b[3] for b in bs)
for s in S: print(s[2], [k for k in (1,2) if inn(out[k],s[3],s[4])])
print(len(out[1]),len(out[2]))
