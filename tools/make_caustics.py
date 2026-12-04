"""Makes two seamless water-caustics tiles (white light network on transparent) for the animated water.
Usage: python3 tools/make_caustics.py ASSETS_DIR      (needs numpy, pillow)"""
import sys, os, numpy as np
from PIL import Image, ImageFilter

def tile(seed, cells, size=256, sharp=9.0):
    rng = np.random.default_rng(seed)
    pts = rng.random((cells, 2))
    y, x = np.mgrid[0:size, 0:size] / size
    # gentle, periodic domain warp makes the cells look like rippling light instead of a honeycomb
    wx = x + 0.035 * np.sin(2 * np.pi * (y * 2 + 0.3)) + 0.02 * np.sin(2 * np.pi * (x * 3 + y))
    wy = y + 0.035 * np.sin(2 * np.pi * (x * 2 + 0.7)) + 0.02 * np.sin(2 * np.pi * (y * 3 - x))
    d = []
    for px, py in pts:
        dx = np.abs(wx - px) % 1.0; dx = np.minimum(dx, 1 - dx)
        dy = np.abs(wy - py) % 1.0; dy = np.minimum(dy, 1 - dy)
        d.append(np.hypot(dx, dy))
    d = np.sort(np.stack(d), axis=0)
    edge = (d[1] - d[0]) * np.sqrt(cells)          # 0 on the borders between cells
    a = np.exp(-edge * sharp) * 0.95 + np.exp(-edge * 2.2) * 0.22
    a = np.clip(a, 0, 1)
    im = Image.fromarray((a * 255).astype('uint8'), 'L')
    big = Image.new('L', (size * 3, size * 3))
    for i in range(3):
        for j in range(3): big.paste(im, (i * size, j * size))
    im = big.filter(ImageFilter.GaussianBlur(0.7)).crop((size, size, size * 2, size * 2))
    out = Image.new('RGBA', (size, size), (255, 255, 255, 0)); out.putalpha(im)
    return out

out = os.path.join(sys.argv[1], 'water'); os.makedirs(out, exist_ok=True)
tile(3, 26).save(os.path.join(out, 'caustics_a.webp'), lossless=True)
tile(11, 14, sharp=7.0).save(os.path.join(out, 'caustics_b.webp'), lossless=True)
