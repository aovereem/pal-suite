# comp.py frame.json plan.tga tex1.png[,tex2.png..] minimap.png out.tga [keep.json]
# Outdoor-style dungeon picture in an existing MapPal frame: walkable floor = game textures (WMO floors from texfloor,
# terrain floors from the minimap), everything else = the minimap muted and dimmed for context, dark outline.
# frame.json: {"top","left","ypp"} of the MapPal map + {"ptop","pleft","pypp"} of the plan render.
# keep.json (optional): {"drop":[[xmin,xmax,ymin,ymax],...], "keep":[[...]]} world boxes: walkable terrain in a drop box
# becomes surroundings unless also in a keep box (e.g. outside a city gate).
import sys, json, numpy as np
from PIL import Image, ImageFilter
F = json.load(open(sys.argv[1])); pl = np.asarray(Image.open(sys.argv[2]).convert('RGB'), np.float32)
texs = [np.asarray(Image.open(t).convert('RGB'), np.float32) for t in sys.argv[3].split(',') if t]
mm = np.asarray(Image.open(sys.argv[4]).convert('RGB'), np.float32); out_ = sys.argv[5]
K = json.load(open(sys.argv[6])) if len(sys.argv) > 6 else {}
N = mm.shape[0]; r, cc = np.mgrid[0:N, 0:N]
x = F['top'] - (r + .5) * F['ypp']; y = F['left'] - (cc + .5) * F['ypp']
M = pl.shape[0]
nr = ((F['ptop'] - x) / F['pypp']).astype(int); nc = ((F['pleft'] - y) / F['pypp']).astype(int)
ok = (nr >= 0) & (nr < M) & (nc >= 0) & (nc < M); nr = np.clip(nr, 0, M - 1); nc = np.clip(nc, 0, M - 1)
P = pl[nr, nc]; bg = pl[2, 2]
walk = (np.abs(P - bg).sum(2) > 6) & ok
tex = np.zeros(walk.shape, bool); TX = np.zeros_like(mm)
for t in texs:
    R = t[nr, nc]; h = (np.abs(R - P).sum(2) > 6) & walk & ~tex
    TX[h] = R[h]; tex |= h
def box(b): return (x >= b[0]) & (x <= b[1]) & (y >= b[2]) & (y <= b[3])
for b in K.get('drop', []):
    d = box(b) & ~tex
    for kb in K.get('keep', []): d &= ~box(kb)
    walk &= ~d
grey = mm.mean(2, keepdims=True)
out = (mm * 0.55 + grey * 0.45) * float(K.get('dim', 0.45))
tw = walk & ~tex
out[tw] = mm[tw] * float(K.get('ground', 0.95))
# a touch of the plan's height shading on terrain floors (lighter = higher)
sh = P.mean(2) / max(1.0, P[walk].mean()) if walk.any() else 1
out[tw] *= np.clip(0.8 + 0.25 * sh[tw], 0.7, 1.15)[:, None]
out[tex] = TX[tex]
# where the minimap is too dark to read (caves, night-dark tiles) or the plan marks water/lava, use the plan's own colours
lum = mm.mean(2); wet = (P[..., 2] > P[..., 0] + 25) | (P[..., 0] > P[..., 1] + 60)
use = walk & ~tex & ((lum < float(K.get('darkmm', 48))) | wet)
out[use] = P[use]
nod = (np.abs(mm - 109).max(2) < 5) & ~walk   # minimap tiles with no ground (flat grey): plain dark
out[nod] = [22, 18, 14]
e = np.asarray(Image.fromarray((walk * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
out[e & ~walk] = [18, 14, 10]
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).convert('RGBA').save(out_)
print('walk px', int(walk.sum()), 'textured', int(tex.sum()))
