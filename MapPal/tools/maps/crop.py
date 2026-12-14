# crop.py D C wdtFDID xmin xmax ymin ymax pad size outbase [marks json]
import sys, io, struct, json
sys.path.insert(0, '/'.join(__file__.split('/')[:-2]) + '/terrain')
from casc import Casc
from PIL import Image, ImageDraw
D, C, f = sys.argv[1], sys.argv[2], int(sys.argv[3])
xmin, xmax, ymin, ymax, pad = map(float, sys.argv[4:9]); size = int(sys.argv[9]); out = sys.argv[10]
marks = json.loads(sys.argv[11]) if len(sys.argv) > 11 else []
c = Casc(D, C); b = c.read_fdid(f); mm = {}
i = 0
while i < len(b):
    tag = b[i:i+4][::-1].decode(); n = struct.unpack_from('<I', b, i+4)[0]
    if tag == 'MAID':
        for k in range(4096):
            v = struct.unpack_from('<8I', b, i+8+k*32)
            if v[7]: mm[(k % 64, k // 64)] = v[7]
    i += 8 + n
T = 533.3333333; P = T / 512
# world box (north x, west y) -> global pixel
side = max(xmax - xmin, ymax - ymin) + 2 * pad
cx, cy = (xmin + xmax) / 2, (ymin + ymax) / 2
top, left = cx + side / 2, cy + side / 2
gx0 = (32 * T - left) / P; gy0 = (32 * T - top) / P; sp = side / P
tx0, ty0 = int(gx0 // 512), int(gy0 // 512); tx1, ty1 = int((gx0 + sp) // 512), int((gy0 + sp) // 512)
big = Image.new('RGB', ((tx1 - tx0 + 1) * 512, (ty1 - ty0 + 1) * 512), (20, 16, 12))
miss = 0
for tx in range(tx0, tx1 + 1):
    for ty in range(ty0, ty1 + 1):
        if (tx, ty) in mm:
            try:
                big.paste(Image.open(io.BytesIO(c.read_fdid(mm[(tx, ty)]))).convert('RGB'), ((tx - tx0) * 512, (ty - ty0) * 512))
            except Exception as e: miss += 1
        else: miss += 1
ox, oy = gx0 - tx0 * 512, gy0 - ty0 * 512
crop = big.crop((round(ox), round(oy), round(ox + sp), round(oy + sp))).resize((size, size), Image.LANCZOS)
crop.save(out + '.tga')
ypp = side / size
pv = crop.copy(); d = ImageDraw.Draw(pv)
for m in marks:
    px, py = (left - m[2]) / ypp, (top - m[1]) / ypp
    d.ellipse((px-5, py-5, px+5, py+5), outline=(255, 0, 0), width=2); d.text((px+7, py-6), m[0], fill=(255, 255, 0))
pv.save(out + '_mark.png')
print('top', round(top, 3), 'left', round(left, 3), 'ypp', round(ypp, 6), 'tiles', tx0, ty0, tx1, ty1, 'missing', miss)
