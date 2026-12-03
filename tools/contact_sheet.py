"""Übersichtsbild aller fertigen Tierbilder mit eingezeichnetem Feldraster (zur Kontrolle)."""
import sys, pathlib
from PIL import Image, ImageDraw
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from shapes import all_shapes, ROOT

names = sorted(p.stem for p in (ROOT / "assets/animals").glob("*.png"))
shapes = all_shapes(); U = 80; per = 7
rows = [names[i:i + per] for i in range(0, len(names), per)]
sheet = Image.new("RGB", (per * (3 * U + 16) + 16, len(rows) * (3 * U + 16) + 16), (255, 236, 214))
d = ImageDraw.Draw(sheet)
for r, row in enumerate(rows):
    for c, n in enumerate(row):
        cells = shapes[n]["cells"]; ox = 16 + c * (3 * U + 16); oy = 16 + r * (3 * U + 16)
        for x, y in cells:
            d.rectangle((ox + x * U, oy + y * U, ox + (x + 1) * U, oy + (y + 1) * U), fill=(255, 250, 240), outline=(120, 170, 255))
        im = Image.open(ROOT / "assets/animals" / f"{n}.png")
        im = im.resize((im.width * U // 256, im.height * U // 256), Image.LANCZOS)
        sheet.paste(im, (ox, oy), im)
sheet.save(sys.argv[1] if len(sys.argv) > 1 else ROOT / "docs/animals.png")
