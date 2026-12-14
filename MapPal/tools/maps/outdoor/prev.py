# prev.py map.tga top left ypp P.json stops.json id out.jpg [order...] : route preview with the game's skull/entrance icons
import sys, json
from PIL import Image, ImageDraw, ImageFont
tga, T, L, Y, pj, sj, iid, out = sys.argv[1], *map(float, sys.argv[2:5]), sys.argv[5], sys.argv[6], int(sys.argv[7]), sys.argv[8]
IC = '/mnt/user-data/uploads/AddOns/_retired/mapwork/icons/'
S = {s[1]: s for s in json.load(open(sj)) if s[0] == iid}; P = json.load(open(pj))
order = [int(v) for v in sys.argv[9:]] or sorted(S)
im = Image.open(tga).convert('RGBA'); d = ImageDraw.Draw(im)
px = lambda x, y: ((L - y) / Y, (T - x) / Y)
for a, b in zip(order, order[1:]):
    p = P.get('%d>%d' % (min(a, b), max(a, b)))
    if not p: print('no path', a, b); continue
    d.line([px(q[0], q[1]) for q in p], fill=(60, 220, 255, 255), width=4)
sk = Image.open(IC + 'skull_red.png').convert('RGBA').resize((30, 30)); en = Image.open(IC + 'dungeon_icon.png').convert('RGBA').resize((36, 36))
f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 15)
for n, k in enumerate(order):
    st = S[k]; a, b = px(st[3], st[4]); ic = en if k == 0 else sk
    im.alpha_composite(ic, (int(a - ic.width / 2), int(b - ic.height / 2)))
    d.text((a + 17, b - 9), st[2] if k == 0 else '%d. %s' % (n, st[2]), fill='white', font=f, stroke_width=2, stroke_fill='black')
im.convert('RGB').save(out, quality=88)
