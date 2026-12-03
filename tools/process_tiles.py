"""Stellt die Feld-Symbole (Sonne, Pfütze, Kissen, Busch) frei und skaliert sie auf 256 px."""
import pathlib, sys
from PIL import Image
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from process import cutout, ROOT

for p in sorted((ROOT / "art/raw_tiles").glob("*.png")):
    spr = cutout(Image.open(p), largest=False)
    s = 248 / max(spr.size)
    spr = spr.resize((round(spr.width * s), round(spr.height * s)), Image.LANCZOS)
    out = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    out.paste(spr, ((256 - spr.width) // 2, (256 - spr.height) // 2), spr)
    out.save(ROOT / "assets/tiles" / p.name)
    print(p.name, spr.size)
