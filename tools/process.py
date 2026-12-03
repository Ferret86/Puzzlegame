"""Macht aus den Rohbildern (weisser Hintergrund) fertige Spielgrafiken:
freistellen, auf die Feldgrösse einpassen und hart auf die Feldform zuschneiden.
Aufruf: python3 tools/process.py [name ...]   (ohne Namen: alle vorhandenen Rohbilder)"""
import sys, pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from shapes import all_shapes, ROOT

CELL = 256          # Pixel pro Feld
PAD = 0.035         # Abstand zum Feldrand (Anteil eines Feldes)
RADIUS = 0.2        # Eckenradius der Zuschneideform

def cutout(img, largest=True):
    """Hintergrund = alles Weissliche, das mit dem Bildrand verbunden ist."""
    a = np.asarray(img.convert("RGB")).astype(int)
    whitish = (a.min(axis=2) > 228) & ((a.max(axis=2) - a.min(axis=2)) < 22)
    lab, _ = ndimage.label(whitish)
    edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    bg = np.isin(lab, edge[edge > 0])
    fg = ndimage.binary_opening(~bg, iterations=2)              # Krümel entfernen
    lab2, n = ndimage.label(fg)
    if n > 1 and largest:                                                   # nur das grösste Stück behalten
        sizes = ndimage.sum(fg, lab2, range(1, n + 1))
        fg = lab2 == (1 + int(np.argmax(sizes)))
    fg = ndimage.binary_fill_holes(fg)
    fg = ndimage.binary_erosion(fg, iterations=2)               # weissen Saum abtragen
    alpha = Image.fromarray((fg * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
    out = img.convert("RGBA"); out.putalpha(alpha)
    ys, xs = np.where(fg)
    return out.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))

def shape_mask(cells, w, h, ss=2):
    u = CELL * ss; m = Image.new("L", (w * u, h * u), 0); d = ImageDraw.Draw(m)
    r = int(RADIUS * u); cs = set(cells)
    for x, y in cells:
        d.rounded_rectangle((x * u, y * u, (x + 1) * u - 1, (y + 1) * u - 1), r, fill=255)
        if (x + 1, y) in cs: d.rectangle((x * u + u // 2, y * u, x * u + u * 3 // 2, (y + 1) * u - 1), fill=255)
        if (x, y + 1) in cs: d.rectangle((x * u, y * u + u // 2, (x + 1) * u - 1, y * u + u * 3 // 2), fill=255)
        if {(x + 1, y), (x, y + 1), (x + 1, y + 1)} <= cs:
            d.rectangle((x * u + u // 2, y * u + u // 2, x * u + u * 3 // 2, y * u + u * 3 // 2), fill=255)
    return m.resize((w * CELL, h * CELL), Image.LANCZOS)

def process(name, shape):
    cells = [tuple(c) for c in shape["cells"]]
    w = max(c[0] for c in cells) + 1; h = max(c[1] for c in cells) + 1
    spr = cutout(Image.open(ROOT / "art/raw" / f"{name}.png"))
    pad = int(PAD * CELL)
    spr = spr.resize((w * CELL - 2 * pad, h * CELL - 2 * pad), Image.LANCZOS)
    canvas = Image.new("RGBA", (w * CELL, h * CELL), (0, 0, 0, 0))
    canvas.paste(spr, (pad, pad), spr)
    alpha = np.asarray(canvas.getchannel("A")).astype(float) * np.asarray(shape_mask(cells, w, h)).astype(float) / 255
    lost = 1 - alpha.sum() / max(1.0, np.asarray(canvas.getchannel("A")).astype(float).sum())
    canvas.putalpha(Image.fromarray(alpha.astype(np.uint8)))
    canvas.save(ROOT / "assets/animals" / f"{name}.png")
    cover = (alpha > 128).sum() / (len(cells) * CELL * CELL)
    print(f"{name}: abgeschnitten {lost:.1%}, Feldabdeckung {cover:.0%}")

if __name__ == "__main__":
    shapes = all_shapes()
    names = sys.argv[1:] or sorted(p.stem for p in (ROOT / "art/raw").glob("*.png"))
    for n in names:
        process(n, shapes[n])
