# Labels + legend on a render_big.py picture.  Usage: annotate.py in.png out.jpg X0 X1 Y0 Y1 ppy title 'name|x|y|dot' ...
import sys
from PIL import Image, ImageDraw, ImageFont
a = sys.argv; im = Image.open(a[1]).convert('RGB'); X0, X1, Y0, Y1, P = map(float, a[3:8]); title = a[8]
dr = ImageDraw.Draw(im)
def font(n):
    for f in ('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf'):
        try: return ImageFont.truetype(f, n)
        except Exception: pass
    return ImageFont.load_default()
F, FS = font(int(34 * P)), font(int(24 * P))
for s in a[9:]:
    nm, x, y, dot = s.split('|'); x, y = float(x), float(y)
    c, r = (Y1 - y) * P, (X1 - x) * P
    if dot == '1':
        dr.ellipse((c - 9, r - 9, c + 9, r + 9), fill=(255, 230, 60), outline=(0, 0, 0), width=3); c += 14; r -= 18
    dr.text((c, r), nm, font=F if dot == '0' else FS, fill=(255, 255, 255), stroke_width=4, stroke_fill=(0, 0, 0))
L = [((120, 150, 70), 'Ground you can walk to'), ((90, 80, 100), 'Flat but cut off (no way up)'), ((40, 38, 38), 'Too steep'),
     ((230, 160, 90), 'Caves, tunnels, buildings (rock above cut away)'), ((40, 90, 160), 'Water'), ((230, 70, 10), 'Lava'), ((255, 220, 40), 'Route found by the walk map')]
x0, y0 = 20, im.size[1] - 20 - 34 * len(L) - 50
dr.rectangle((x0, y0, x0 + 760, im.size[1] - 20), fill=(20, 20, 20))
dr.text((x0 + 14, y0 + 8), title, font=FS, fill=(255, 255, 255))
for k, (col, t) in enumerate(L):
    yy = y0 + 48 + 34 * k; dr.rectangle((x0 + 14, yy, x0 + 40, yy + 24), fill=col); dr.text((x0 + 52, yy), t, font=font(22), fill=(230, 230, 230))
im.save(a[2], quality=88); print(a[2], im.size)
