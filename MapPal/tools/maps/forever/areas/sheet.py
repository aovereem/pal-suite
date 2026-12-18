# sheet.py tga fa.json top left ypp names.json out.jpg  -> map with subzone cells tinted + names + world grid
import sys, json
from PIL import Image, ImageDraw, ImageFont
tga, fa, top, left, ypp, names, out = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4]), float(sys.argv[5]), json.loads(sys.argv[6]), sys.argv[7]
im = Image.open(tga).convert('RGBA'); W, H = im.size
S = W  # px per frame side (frame is square: ypp*1024 yd over 1024 px... texture may be W wide)
yd = ypp * 1024
def px(x, y): return ((left - y) / yd * W, (top - x) / yd * W)
ov = Image.new('RGBA', im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
cols = [(255,80,80),(80,255,80),(80,160,255),(255,255,80),(255,80,255),(80,255,255),(255,160,60),(160,80,255),(200,200,200),(120,255,160)]
d2 = json.load(open(fa))
cell = 533.333/16 / yd * W
lab = []
for i, (k, pts) in enumerate(sorted(d2['areas'].items())):
    if k not in names: continue
    c = cols[i % len(cols)]
    for x, y in pts:
        u, v = px(x, y); d.rectangle([u-cell/2, v-cell/2, u+cell/2, v+cell/2], fill=c + (60,), outline=c + (140,))
    xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
    lab.append((names[k], px(sum(xs)/len(xs), sum(ys)/len(ys)), c))
im = Image.alpha_composite(im, ov); d = ImageDraw.Draw(im)
f = ImageFont.load_default(size=22) if hasattr(ImageFont, 'load_default') else None
# world grid every 100 yd
import math
step = 100
for gx in range(int(math.floor((top - yd)/step))*step, int(top)+step, step):
    v = (top - gx) / yd * W; d.line([(0, v), (W, v)], fill=(255,255,255,50)); d.text((2, v+2), 'x%d' % gx, fill=(255,255,255,180), font=ImageFont.load_default(size=14))
for gy in range(int(math.floor((left - yd)/step))*step, int(left)+step, step):
    u = (left - gy) / yd * W; d.line([(u, 0), (u, H)], fill=(255,255,255,50)); d.text((u+2, 2), 'y%d' % gy, fill=(255,255,255,180), font=ImageFont.load_default(size=14))
for n, (u, v), c in lab:
    d.text((u, v), n, fill=c + (255,), font=f, anchor='mm', stroke_width=3, stroke_fill=(0,0,0,255))
im.convert('RGB').save(out, quality=85)
print(W, H)
