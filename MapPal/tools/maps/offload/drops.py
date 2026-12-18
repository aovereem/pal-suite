import json, math, sys
for f in sys.argv[1:]:
    d=json.load(open(f)); spots={}
    for k,pts in d.items():
        for a,b in zip(pts,pts[1:]):
            if a[2]-b[2]>5 and math.dist(a[:2],b[:2])<14:
                key=(round(a[0]),round(a[1]),round(a[2]),round(b[2]))
                spots.setdefault(key,[]).append(k)
    print(f, len(d), 'legs')
    for s,ks in sorted(spots.items(), key=lambda t:-len(t[1])): print('  ', s, 'drop', s[2]-s[3], len(ks), ks[:4])
