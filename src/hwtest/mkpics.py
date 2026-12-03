#!/usr/bin/env python3
"""Geometry test pictures (IFF ILBM, 320x256 lores, uncompressed) for MultiView ... SCREEN.

Each picture: colour bands across (as many as the depth allows), and in the last colour (white) a
1-pixel frame, vertical lines every 32 pixels and a diagonal from top left to bottom right.
A wrong modulo / fetch width / pointer step / scroll shows as broken lines or a slanted picture.
p1 p4 p5 p8: 1, 4, 5, 8 planes; ham6, ham8: a smooth gradient with the same lines.
"""
import struct, colorsys, sys

W, H = 320, 256

def chunk(tag, data):
    pad = b'\0' if len(data) & 1 else b''
    return tag + struct.pack('>I', len(data)) + data + pad

def ilbm(pix, planes, pal, camg):
    rowbytes = ((W + 15) // 16) * 2
    body = bytearray()
    for y in range(H):
        for p in range(planes):
            row = bytearray(rowbytes)
            for x in range(W):
                if (pix[y][x] >> p) & 1:
                    row[x >> 3] |= 0x80 >> (x & 7)
            body += row
    bmhd = struct.pack('>HHhhBBBBHBBhh', W, H, 0, 0, planes, 0, 0, 0, 0, 10, 11, W, H)
    cmap = bytes(c for rgb in pal for c in rgb)
    form = b'ILBM' + chunk(b'BMHD', bmhd) + chunk(b'CAMG', struct.pack('>I', camg)) \
        + chunk(b'CMAP', cmap) + chunk(b'BODY', bytes(body))
    return b'FORM' + struct.pack('>I', len(form)) + form

def line(x, y):
    return x == 0 or y == 0 or x == W - 1 or y == H - 1 or x % 32 == 0 or x * (H - 1) // (W - 1) == y

def indexed(planes):
    n = 1 << planes
    pal = [(0, 0, 0)]
    for i in range(1, n - 1):
        r, g, b = colorsys.hsv_to_rgb((i - 1) / max(1, n - 2), 0.8, 0.7)
        pal.append((int(r * 255), int(g * 255), int(b * 255)))
    pal.append((255, 255, 255))
    bands = max(1, n - 2)
    pix = []
    for y in range(H):
        row = []
        for x in range(W):
            if line(x, y):
                row.append(n - 1)
            elif n == 2:
                row.append(0)
            else:
                row.append(1 + x * bands // W)
        pix.append(row)
    return ilbm(pix, planes, pal, 0x00021000)

def ham(planes):
    db = planes - 2                        # data bits: 4 (HAM6) or 6 (HAM8)
    nb = 1 << db                           # base colours
    sh = 8 - db
    lvl = int(round(nb ** (1 / 3)))        # cube of base colours
    base = []
    for i in range(nb):
        q = (i // (lvl * lvl), (i // lvl) % lvl, i % lvl)
        base.append(tuple(min(255, v * 255 // max(1, lvl - 1)) for v in q) if i < lvl ** 3 else (0, 0, 0))
    white = max(range(nb), key=lambda i: sum(base[i]))
    base[white] = (255, 255, 255)
    def enc(ctl, val):                     # control in the two top planes (ILBM / graphics.library: HAM6
        return (ctl << db) | val           # planes 4-5, HAM8 planes 6-7; for HAM8 the OS rotates them to BPL1-2)
    def dec_mod(cur, gun, val):
        c = list(cur)
        c[gun] = (val << sh) | (val >> (db - sh)) if planes == 6 else (val << 2) | (cur[gun] & 3)
        return tuple(c)
    pix = []
    for y in range(H):
        row, cur = [], None
        for x in range(W):
            if line(x, y):
                row.append(enc(0, white)); cur = base[white]; continue
            t = (int(255 * x / (W - 1)), int(255 * y / (H - 1)), int(255 * (1 - x / (W - 1)) * (1 - y / (H - 1)) ** 0.5))
            best = None
            for i, c in enumerate(base):
                e = sum((a - b) ** 2 for a, b in zip(c, t))
                if best is None or e < best[0]:
                    best = (e, enc(0, i), c)
            if cur is not None:
                for ctl, gun in ((2, 0), (3, 1), (1, 2)):   # 10 red, 11 green, 01 blue
                    v = t[gun] >> sh
                    c = dec_mod(cur, gun, v)
                    e = sum((a - b) ** 2 for a, b in zip(c, t))
                    if e < best[0]:
                        best = (e, enc(ctl, v), c)
            row.append(best[1]); cur = best[2]
        pix.append(row)
    return ilbm(pix, planes, base, 0x00021800)

if __name__ == '__main__':
    out = sys.argv[1]
    for p in (1, 4, 5, 8):
        open('%s/p%d.iff' % (out, p), 'wb').write(indexed(p))
    open(out + '/ham6.iff', 'wb').write(ham(6))
    open(out + '/ham8.iff', 'wb').write(ham(8))
