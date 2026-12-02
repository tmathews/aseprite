#!/usr/bin/env python3
# Tiny PNG helpers for the Wayland GUI tests (no third-party modules).
#
#   png_diff.py diff A.png B.png [x y w h]  -> number of pixels that differ
#   png_diff.py check A.png                 -> "ok WxH" if it's a valid PNG
import struct
import sys
import zlib


def load(path):
    data = open(path, 'rb').read()
    if data[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError('not a PNG')
    i = 8
    w = h = 0
    color_type = 2
    idat = b''
    while i < len(data):
        length = struct.unpack('>I', data[i:i + 4])[0]
        kind = data[i + 4:i + 8]
        chunk = data[i + 8:i + 8 + length]
        if kind == b'IHDR':
            w, h = struct.unpack('>II', chunk[:8])
            color_type = chunk[9]
        elif kind == b'IDAT':
            idat += chunk
        i += 12 + length
    bpp = {2: 3, 6: 4}[color_type]
    raw = zlib.decompress(idat)
    stride = w * bpp
    rows = []
    prev = bytearray(stride)
    p = 0
    for _ in range(h):
        f = raw[p]
        line = bytearray(raw[p + 1:p + 1 + stride])
        p += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                pr = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        rows.append(line)
        prev = line
    return w, h, bpp, rows


def main():
    cmd = sys.argv[1]
    if cmd == 'check':
        w, h, _, _ = load(sys.argv[2])
        print('ok %dx%d' % (w, h))
    elif cmd == 'diff':
        w, h, bpp, a = load(sys.argv[2])
        w2, h2, bpp2, b = load(sys.argv[3])
        if (w, h) != (w2, h2):
            print(w * h)
            return
        x0, y0, rw, rh = 0, 0, w, h
        if len(sys.argv) >= 8:
            x0, y0, rw, rh = map(int, sys.argv[4:8])
        n = 0
        for y in range(max(0, y0), min(h, y0 + rh)):
            ra, rb = a[y], b[y]
            for x in range(max(0, x0), min(w, x0 + rw)):
                if ra[x * bpp:x * bpp + 3] != rb[x * bpp2:x * bpp2 + 3]:
                    n += 1
        print(n)


main()
