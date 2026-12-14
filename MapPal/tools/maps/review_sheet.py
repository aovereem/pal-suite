import re, json
from PIL import Image, ImageDraw
U = '/mnt/user-data/uploads/AddOns/_retired/mapwork/'
src = open('/tmp/gen/maps.lua').read()
copies = dict((f, s) for s, f in json.load(open('/tmp/gen/copies.json')))
# parse pages crudely: each tex block followed by top/left/ypp and spots until next tex
blocks = re.split(r'(?=tex = ")', src)[1:]
tiles = []
for b in blocks:
    f = re.match(r'tex = "[^"]*\\\\([^"\\]+)"', b).group(1)
    top, left, ypp = [float(re.search(k + r' = (-?[\d.]+)', b).group(1)) for k in ('top', 'left', 'ypp')]
    im = Image.open(U + copies[f] + '.tga').convert('RGB'); d = ImageDraw.Draw(im)
    for m in re.finditer(r'\{ "((?:[^"\\]|\\.)*)", (-?[\d.]+), (-?[\d.]+)(, "(door|ramp)")?', b):
        nm, x, y, kind = m.group(1), float(m.group(2)), float(m.group(3)), m.group(5)
        u, v = (left - y) / ypp, (top - x) / ypp
        col = (80, 255, 80) if kind == 'door' else (80, 200, 255) if kind == 'ramp' else (255, 255, 255)
        d.ellipse((u - 7, v - 7, u + 7, v + 7), outline=(0, 0, 0), fill=col, width=2)
        if kind != 'ramp': d.text((u + 9, v - 6), nm[:28], fill=col, stroke_width=2, stroke_fill=(0, 0, 0))
    d.text((8, 8), f, fill=(255, 220, 0), stroke_width=2, stroke_fill=(0, 0, 0))
    tiles.append((f, im.resize((640, 640), Image.LANCZOS)))
for n in range(0, len(tiles), 6):
    s = Image.new('RGB', (1920, 1280), (0, 0, 0))
    for i, (f, im) in enumerate(tiles[n:n + 6]): s.paste(im, ((i % 3) * 640, (i // 3) * 640))
    s.save('/tmp/gen/rev%d.png' % (n // 6))
print(len(tiles))
