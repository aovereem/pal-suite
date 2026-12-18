#!/usr/bin/env python3
"""Convert TGA/PNG pictures to BLP2 (DXT5 with mipmaps, or DXT1 with --dxt1) for WoW.
usage: tga2blp.py [--dxt1] in.tga [in2.tga ...]  -> writes in.blp next to each input
Needs: pip install etcpak pillow"""
import sys, struct
from PIL import Image
import etcpak

def mips(im):
    out = [im]
    w, h = im.size
    while w > 4 or h > 4:
        w, h = max(4, w // 2), max(4, h // 2)
        out.append(im.resize((w, h), Image.LANCZOS))
    return out

def blp(path, dxt1=False):
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    datas = []
    for m in mips(im):
        raw = m.tobytes()
        datas.append(etcpak.compress_bc1(raw, *m.size) if dxt1 else etcpak.compress_bc3(raw, *m.size))
    offs, sizes, pos = [], [], 1172
    for d in datas:
        offs.append(pos); sizes.append(len(d)); pos += len(d)
    offs += [0] * (16 - len(offs)); sizes += [0] * (16 - len(sizes))
    hdr = b"BLP2" + struct.pack("<IBBBBII", 1, 2, 1 if dxt1 else 8, 0 if dxt1 else 7, 1, w, h)
    hdr += struct.pack("<16I", *offs) + struct.pack("<16I", *sizes) + b"\0" * 1024
    out = path.rsplit(".", 1)[0] + ".blp"
    with open(out, "wb") as f:
        f.write(hdr); [f.write(d) for d in datas]
    return out

if __name__ == "__main__":
    a = sys.argv[1:]
    d1 = "--dxt1" in a
    for p in a:
        if not p.startswith("--"): print(blp(p, d1))
