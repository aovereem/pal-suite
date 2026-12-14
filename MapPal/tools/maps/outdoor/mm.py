# mm.py D C wdtFDID top left ypp size out.png : the game's minimap tiles stitched exactly under a MapPal map frame
import sys, io, struct
sys.path.insert(0, sys.argv[0].rsplit('/', 1)[0] + '/../../../../_retired/mapwork'); sys.path.insert(0, __import__('os').path.expanduser('~/terrain'))
from casc import Casc
from PIL import Image
D, C, f = sys.argv[1], sys.argv[2], int(sys.argv[3])
top, left, ypp = map(float, sys.argv[4:7]); size = int(sys.argv[7]); out = sys.argv[8]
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
side = ypp * size
gx0 = (32 * T - left) / P; gy0 = (32 * T - top) / P; sp = side / P
tx0, ty0 = int(gx0 // 512), int(gy0 // 512); tx1, ty1 = int((gx0 + sp) // 512), int((gy0 + sp) // 512)
big = Image.new('RGB', ((tx1 - tx0 + 1) * 512, (ty1 - ty0 + 1) * 512), (20, 16, 12))
miss = 0
for tx in range(tx0, tx1 + 1):
    for ty in range(ty0, ty1 + 1):
        if (tx, ty) in mm:
            try: big.paste(Image.open(io.BytesIO(c.read_fdid(mm[(tx, ty)]))).convert('RGB'), ((tx - tx0) * 512, (ty - ty0) * 512))
            except Exception: miss += 1
        else: miss += 1
ox, oy = gx0 - tx0 * 512, gy0 - ty0 * 512
big.crop((round(ox), round(oy), round(ox + sp), round(oy + sp))).resize((size, size), Image.LANCZOS).save(out)
print('tiles', tx0, ty0, tx1, ty1, 'missing', miss)
